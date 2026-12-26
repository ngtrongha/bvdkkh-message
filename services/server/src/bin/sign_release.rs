use base64::{
    Engine as _,
    engine::general_purpose::{STANDARD, URL_SAFE_NO_PAD},
};
use ed25519_dalek::{Signature, Signer, SigningKey, Verifier, VerifyingKey};
use rand::RngCore;
use serde_json::Value;
use std::path::PathBuf;
use std::process::ExitCode;

fn decode_b64_any(raw: &str) -> Result<Vec<u8>, String> {
    let trimmed = raw.trim();
    URL_SAFE_NO_PAD
        .decode(trimmed)
        .or_else(|_| STANDARD.decode(trimmed))
        .map_err(|e| format!("invalid base64 key/signature: {e}"))
}

fn format_artifact(artifacts: Option<&serde_json::Map<String, Value>>, key: &str) -> String {
    let Some(a) = artifacts.and_then(|m| m.get(key)).and_then(Value::as_object) else {
        return String::new();
    };
    let filename = a.get("filename").and_then(Value::as_str).unwrap_or("").trim();
    if filename.is_empty() {
        return String::new();
    }
    let sha256 = a
        .get("sha256")
        .and_then(Value::as_str)
        .unwrap_or("")
        .trim()
        .to_ascii_lowercase();
    let size_bytes = a.get("size_bytes").and_then(Value::as_i64).unwrap_or(0);
    format!("{filename}:{sha256}:{size_bytes}")
}

/// Deterministic payload matching `AppReleaseInfo.canonicalSignaturePayload()` in Dart.
fn canonical_payload(manifest: &Value) -> Result<String, String> {
    let obj = manifest
        .as_object()
        .ok_or_else(|| "latest.json root must be an object".to_string())?;
    let raw_version = obj
        .get("version")
        .and_then(Value::as_str)
        .unwrap_or("")
        .trim();
    let version = raw_version
        .strip_prefix('v')
        .or_else(|| raw_version.strip_prefix('V'))
        .unwrap_or(raw_version);
    if version.is_empty() {
        return Err("manifest missing non-empty 'version'".to_string());
    }
    let build_number = obj.get("build_number").and_then(Value::as_i64).unwrap_or(0);
    let raw_tag = obj.get("tag").and_then(Value::as_str).unwrap_or("").trim();
    let tag = if raw_tag.is_empty() {
        format!("v{version}")
    } else {
        raw_tag.to_string()
    };
    let artifacts = obj.get("artifacts").and_then(Value::as_object);
    Ok([
        version.to_string(),
        build_number.to_string(),
        tag,
        format_artifact(artifacts, "windows_exe"),
        format_artifact(artifacts, "windows_msi"),
        format_artifact(artifacts, "windows_zip"),
    ]
    .join("|"))
}

fn signing_key_from_b64(seed_b64: &str) -> Result<SigningKey, String> {
    let bytes = decode_b64_any(seed_b64)?;
    let seed: [u8; 32] = bytes
        .try_into()
        .map_err(|_| "UPDATE_SIGNING_PRIVATE_KEY_B64 must decode to 32 bytes".to_string())?;
    Ok(SigningKey::from_bytes(&seed))
}

fn verifying_key_from_b64(pub_b64: &str) -> Result<VerifyingKey, String> {
    let bytes = decode_b64_any(pub_b64)?;
    let raw: [u8; 32] = bytes
        .try_into()
        .map_err(|_| "public key must decode to 32 bytes".to_string())?;
    VerifyingKey::from_bytes(&raw).map_err(|e| format!("invalid Ed25519 public key: {e}"))
}

fn sign_manifest_value(manifest: &mut Value, seed_b64: &str) -> Result<String, String> {
    let payload = canonical_payload(manifest)?;
    let signing_key = signing_key_from_b64(seed_b64)?;
    let sig: Signature = signing_key.sign(payload.as_bytes());
    let sig_b64 = URL_SAFE_NO_PAD.encode(sig.to_bytes());
    manifest
        .as_object_mut()
        .ok_or_else(|| "latest.json root must be an object".to_string())?
        .insert("signature".to_string(), Value::String(sig_b64.clone()));
    Ok(sig_b64)
}

fn verify_manifest_value(manifest: &Value, pub_b64: &str) -> Result<(), String> {
    let payload = canonical_payload(manifest)?;
    let sig_b64 = manifest
        .get("signature")
        .and_then(Value::as_str)
        .unwrap_or("")
        .trim();
    if sig_b64.is_empty() {
        return Err("manifest is missing 'signature'".to_string());
    }
    let sig_bytes: [u8; 64] = decode_b64_any(sig_b64)?
        .try_into()
        .map_err(|_| "signature must decode to 64 bytes".to_string())?;
    let sig = Signature::from_bytes(&sig_bytes);
    let vk = verifying_key_from_b64(pub_b64)?;
    vk.verify(payload.as_bytes(), &sig)
        .map_err(|_| "Ed25519 signature verification failed".to_string())
}

fn usage() {
    eprintln!(
        "Usage:\n  \
         sign_release keygen\n  \
         sign_release sign <path/to/latest.json> [--key-env VAR | --key-b64 B64]\n  \
         sign_release verify <path/to/latest.json> --pub-b64 B64"
    );
}

fn run(args: &[String]) -> Result<(), String> {
    let cmd = args.first().map(String::as_str).unwrap_or("");
    match cmd {
        "keygen" => {
            let mut seed = [0u8; 32];
            rand::rngs::OsRng.fill_bytes(&mut seed);
            let sk = SigningKey::from_bytes(&seed);
            let pk = sk.verifying_key();
            println!("UPDATE_SIGNING_PRIVATE_KEY_B64={}", URL_SAFE_NO_PAD.encode(seed));
            println!(
                "UPDATE_SIGNING_PUBLIC_KEY_B64={}",
                URL_SAFE_NO_PAD.encode(pk.to_bytes())
            );
            Ok(())
        }
        "sign" => {
            let path = args
                .get(1)
                .map(PathBuf::from)
                .ok_or_else(|| "missing <path/to/latest.json>".to_string())?;
            let mut key_env = "UPDATE_SIGNING_PRIVATE_KEY_B64".to_string();
            let mut key_b64: Option<String> = None;
            let mut i = 2;
            while i < args.len() {
                match args[i].as_str() {
                    "--key-env" => {
                        key_env = args
                            .get(i + 1)
                            .cloned()
                            .ok_or_else(|| "missing value for --key-env".to_string())?;
                        i += 2;
                    }
                    "--key-b64" => {
                        key_b64 = Some(
                            args.get(i + 1)
                                .cloned()
                                .ok_or_else(|| "missing value for --key-b64".to_string())?,
                        );
                        i += 2;
                    }
                    other => return Err(format!("unknown argument: {other}")),
                }
            }
            let secret = match key_b64 {
                Some(k) => k,
                None => std::env::var(&key_env)
                    .map_err(|_| format!("environment variable '{key_env}' is not set"))?,
            };
            let raw = std::fs::read_to_string(&path)
                .map_err(|e| format!("failed to read {}: {e}", path.display()))?;
            let mut manifest: Value = serde_json::from_str(&raw)
                .map_err(|e| format!("failed to parse JSON {}: {e}", path.display()))?;
            let sig = sign_manifest_value(&mut manifest, &secret)?;
            let out = serde_json::to_string_pretty(&manifest)
                .map_err(|e| format!("failed to serialize JSON: {e}"))?;
            std::fs::write(&path, format!("{out}\n"))
                .map_err(|e| format!("failed to write {}: {e}", path.display()))?;
            eprintln!("Signed {} (sig len={})", path.display(), sig.len());
            Ok(())
        }
        "verify" => {
            let path = args
                .get(1)
                .map(PathBuf::from)
                .ok_or_else(|| "missing <path/to/latest.json>".to_string())?;
            let mut pub_b64: Option<String> = None;
            let mut i = 2;
            while i < args.len() {
                match args[i].as_str() {
                    "--pub-b64" => {
                        pub_b64 = Some(
                            args.get(i + 1)
                                .cloned()
                                .ok_or_else(|| "missing value for --pub-b64".to_string())?,
                        );
                        i += 2;
                    }
                    other => return Err(format!("unknown argument: {other}")),
                }
            }
            let pub_key = match pub_b64 {
                Some(p) => p,
                None => std::env::var("UPDATE_SIGNING_PUBLIC_KEY_B64")
                    .map_err(|_| "missing --pub-b64 or UPDATE_SIGNING_PUBLIC_KEY_B64".to_string())?,
            };
            let raw = std::fs::read_to_string(&path)
                .map_err(|e| format!("failed to read {}: {e}", path.display()))?;
            let manifest: Value = serde_json::from_str(&raw)
                .map_err(|e| format!("failed to parse JSON {}: {e}", path.display()))?;
            verify_manifest_value(&manifest, &pub_key)?;
            println!("OK: valid Ed25519 signature for {}", path.display());
            Ok(())
        }
        _ => {
            usage();
            Err("invalid subcommand".to_string())
        }
    }
}

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    match run(&args) {
        Ok(()) => ExitCode::SUCCESS,
        Err(msg) => {
            eprintln!("ERROR: {msg}");
            ExitCode::FAILURE
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn canonical_payload_matches_dart_format_and_round_trips_signature() {
        let mut manifest = json!({
            "version": "0.2.0",
            "build_number": 7,
            "tag": "v0.2.0",
            "artifacts": {
                "windows_exe": {
                    "filename": "setup.exe",
                    "url": "/api/v1/releases/download/setup.exe",
                    "sha256": "ABCDEF",
                    "size_bytes": 1234
                },
                "windows_zip": {
                    "filename": "portable.zip",
                    "url": "/api/v1/releases/download/portable.zip",
                    "sha256": "012345",
                    "size_bytes": 5678
                }
            }
        });

        assert_eq!(
            canonical_payload(&manifest).unwrap(),
            "0.2.0|7|v0.2.0|setup.exe:abcdef:1234||portable.zip:012345:5678"
        );

        let seed = [42u8; 32];
        let sk = SigningKey::from_bytes(&seed);
        let priv_b64 = URL_SAFE_NO_PAD.encode(seed);
        let pub_b64 = URL_SAFE_NO_PAD.encode(sk.verifying_key().to_bytes());

        sign_manifest_value(&mut manifest, &priv_b64).unwrap();
        assert!(verify_manifest_value(&manifest, &pub_b64).is_ok());

        // Tampering with sha256 must fail verification
        manifest["artifacts"]["windows_exe"]["sha256"] = json!("deadbeef");
        assert!(verify_manifest_value(&manifest, &pub_b64).is_err());
    }
}
