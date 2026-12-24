//! `patches/bdk_electrum-*.patch` against a fake Electrum server.

use std::collections::BTreeMap;
use std::io::{ErrorKind, Read, Write};
use std::net::{TcpListener, TcpStream};
use std::sync::{Arc, Mutex};
use std::thread;
use std::time::Duration;

use bdk_electrum::bdk_core::bitcoin::{
    absolute::LockTime,
    block::{Header, Version},
    consensus::encode::serialize_hex,
    hashes::Hash,
    transaction, Amount, BlockHash, CompactTarget, ScriptBuf, Transaction, TxMerkleNode, TxOut,
};
use bdk_electrum::bdk_core::spk_client::FullScanRequest;
use bdk_electrum::{electrum_client, BdkElectrumClient};
use serde_json::{json, Value};

const MAX_BATCH: usize = 25;
const TXS: usize = 60;
/// The server answers when the client has been silent for this long, so what it read by then is a batch.
const SILENCE: Duration = Duration::from_millis(50);

/// The largest batch and the number of requests, by method.
type Seen = BTreeMap<String, (usize, usize)>;

/// A transaction that is alone in its block, so its Merkle proof is empty.
fn tx(height: usize) -> Transaction {
    Transaction {
        version: transaction::Version::TWO,
        lock_time: LockTime::from_consensus(height as u32),
        input: vec![],
        output: vec![TxOut {
            value: Amount::from_sat(1_000),
            script_pubkey: ScriptBuf::new(),
        }],
    }
}

fn header(height: usize) -> Header {
    Header {
        version: Version::TWO,
        prev_blockhash: BlockHash::all_zeros(),
        merkle_root: TxMerkleNode::from_byte_array(tx(height).compute_txid().to_byte_array()),
        time: height as u32,
        bits: CompactTarget::from_consensus(0),
        nonce: 0,
    }
}

fn answer(method: &str, params: &Value) -> Value {
    match method {
        "server.version" => json!(["fake", "1.4"]),
        // Every script has the same history, as the scripts of one transaction do.
        "blockchain.scripthash.get_history" => (1..=TXS)
            .map(|h| json!({"tx_hash": tx(h).compute_txid().to_string(), "height": h}))
            .collect(),
        "blockchain.transaction.get" => (1..=TXS)
            .map(tx)
            .find(|tx| tx.compute_txid().to_string() == params[0])
            .map(|tx| json!(serialize_hex(&tx)))
            .expect("known transaction"),
        "blockchain.block.header" => {
            json!(serialize_hex(&header(params[0].as_u64().unwrap() as usize)))
        }
        "blockchain.transaction.get_merkle" => {
            json!({"block_height": params[1], "pos": 0, "merkle": []})
        }
        other => panic!("unexpected request {other}"),
    }
}

/// Reads whole batches and answers each at once, as Electrs does.
fn serve(mut stream: TcpStream, seen: Arc<Mutex<Seen>>) {
    stream.set_read_timeout(Some(SILENCE)).unwrap();
    let (mut unread, mut chunk) = (Vec::new(), [0u8; 65536]);
    loop {
        match stream.read(&mut chunk) {
            Ok(0) => return,
            Ok(n) => unread.extend_from_slice(&chunk[..n]),
            Err(e) if matches!(e.kind(), ErrorKind::WouldBlock | ErrorKind::TimedOut) => {
                let (mut batch, mut answers) = (BTreeMap::<String, usize>::new(), String::new());
                for line in unread.split(|b| *b == b'\n').filter(|l| !l.is_empty()) {
                    let request: Value = serde_json::from_slice(line).unwrap();
                    let method = request["method"].as_str().unwrap();
                    *batch.entry(method.to_string()).or_default() += 1;
                    let result = answer(method, &request["params"]);
                    answers += &format!(
                        "{}\n",
                        json!({"jsonrpc": "2.0", "id": request["id"], "result": result})
                    );
                }
                unread.clear();
                for (method, size) in batch {
                    let mut seen = seen.lock().unwrap();
                    let (largest, total) = seen.entry(method).or_default();
                    *largest = size.max(*largest);
                    *total += size;
                }
                stream.write_all(answers.as_bytes()).unwrap();
            }
            Err(e) => panic!("fake server: {e}"),
        }
    }
}

#[test]
fn a_scan_asks_for_each_proof_once_and_in_small_batches() {
    let listener = TcpListener::bind("127.0.0.1:0").unwrap();
    let url = format!("tcp://{}", listener.local_addr().unwrap());
    let seen = Arc::new(Mutex::new(Seen::new()));
    let server_seen = seen.clone();
    thread::spawn(move || serve(listener.accept().unwrap().0, server_seen));

    let client = BdkElectrumClient::new(electrum_client::Client::new(&url).unwrap());
    let scripts = (0..2u8).map(|i| (u32::from(i), ScriptBuf::from_bytes(vec![0x51 + i])));
    let request = FullScanRequest::builder().spks_for_keychain(0, scripts);
    let response = client.full_scan(request, 20, 5, false).unwrap();

    let anchored: Vec<_> = response
        .tx_update
        .anchors
        .iter()
        .map(|(_, txid)| *txid)
        .collect();
    assert_eq!(
        anchored,
        (1..=TXS).map(|h| tx(h).compute_txid()).collect::<Vec<_>>()
    );

    let seen = seen.lock().unwrap();
    assert_eq!(seen["blockchain.block.header"], (MAX_BATCH, TXS));
    assert_eq!(seen["blockchain.transaction.get_merkle"], (MAX_BATCH, TXS));
}
