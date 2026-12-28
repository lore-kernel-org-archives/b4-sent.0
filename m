From: Tom Fitzhenry <tom@tom-fitzhenry.me.uk>
Date: Mon, 28 Dec 2026 22:37:30 +1100
Subject: [PATCH b4] ez: support openssh keys in auth_new()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-openssh-web-auth-v1-1-d4217d65ea7b@tom-fitzhenry.me.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMzQqDMBAGX0X23AUNGqSvUnpw9avZHqJk/QPx3
 Zu2xxmYOcmQFEb34qSETU2nmKG6FdSHLo5gHTKTK52vnGt5mhHNAu8Q7tYlsAiGxpdeGl9Tzua
 Elx6/5YOkpuff2Spv9Mv3Rdf1AcesOb94AAAA
X-Change-ID: 20261228-openssh-web-auth-bbed5606b564
To: "Kernel.org Tools" <tools@kernel.org>
Cc: Konstantin Ryabitsev <konstantin@linuxfoundation.org>, 
 Tom Fitzhenry <tom@tom-fitzhenry.me.uk>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openssh-sha256; t=1798457863; l=3944;
 i=tom@tom-fitzhenry.me.uk; h=from:subject:message-id;
 bh=SCC3REPgnPOFpSB2z4mLQOCs4xTv7ISJwaMZrgXizN8=;
 b=U1NIU0lHAAAAAQAAAEoAAAAac2stc3NoLWVkMjU1MTlAb3BlbnNzaC5jb20AAAAgDXehCuTKA
 LHgb0dV4iN0i0u2llSZLYgKMx+YPQY94aMAAAAEc3NoOgAAAAZwYXRhdHQAAAAAAAAABnNoYTUx
 MgAAAGcAAAAac2stc3NoLWVkMjU1MTlAb3BlbnNzaC5jb20AAABAiLMfPf0FGXqWCGRfMzi6WO5
 6T70+nJJlbEHLl6a07aixkFgCe++UwDmY4zm/wEyBl3ckTBzM8SEkQJCcyS3lCQEAAPL3
X-Developer-Key: i=tom@tom-fitzhenry.me.uk; a=openssh;
 fpr=SHA256:iW7ZhkItpYkdkVqq2vhEns5lEAcinyFe0f7Wyyt9NdA
X-Endpoint-Received: by B4 Relay for tom@tom-fitzhenry.me.uk/default with auth_id=2025
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The web submission endpoint (misc/send-receive.py) already delegates
signature verification to patatt.PatattMessage.validate(), which
supports openssh keys, including FIDO2 (ed25519-sk) keys.

Read the OpenSSH public key in auth_new() and send its '<type> <key>'
representation so contributors using openssh signing keys can register
with a web submission endpoint.

Signed-off-by: Tom Fitzhenry <tom@tom-fitzhenry.me.uk>
---
 src/b4/ez.py                   | 16 ++++++++++++++++
 src/tests/test_send_receive.py | 39 +++++++++++++++++++++++++++++++++++++++
 2 files changed, 55 insertions(+)

diff --git a/src/b4/ez.py b/src/b4/ez.py
index 20278bc..009b8fb 100644
--- a/src/b4/ez.py
+++ b/src/b4/ez.py
@@ -222,6 +222,22 @@ def auth_new() -> None:
 
         sk = SigningKey(keydata.encode(), encoder=Base64Encoder)
         pubkey = base64.b64encode(sk.verify_key.encode()).decode()
+    elif algo == 'openssh':
+        keypath = pathlib.Path(os.path.expanduser(os.path.expandvars(keydata)))
+        if keypath.suffix != '.pub':
+            pubpath = keypath.with_name(f'{keypath.name}.pub')
+            if pubpath.exists():
+                keypath = pubpath
+        try:
+            parts = keypath.read_text().split()
+            if len(parts) < 2 or not parts[0].startswith(('ssh-', 'ecdsa-', 'sk-')):
+                raise ValueError('not a valid OpenSSH public key')
+            pubkey = f'{parts[0]} {parts[1]}'
+        except (OSError, ValueError) as ex:
+            logger.critical(
+                'CRITICAL: unable to read OpenSSH public key %s: %s', keypath, ex
+            )
+            sys.exit(1)
     else:
         logger.critical(
             'CRITICAL: algorithm %s not currently supported for web endpoint submission',
diff --git a/src/tests/test_send_receive.py b/src/tests/test_send_receive.py
index 8178c08..9af8992 100644
--- a/src/tests/test_send_receive.py
+++ b/src/tests/test_send_receive.py
@@ -13,6 +13,7 @@ import importlib.util
 import logging
 import pathlib
 import re
+import shutil
 import smtplib
 import sqlite3
 import subprocess
@@ -267,6 +268,44 @@ def test_auth_lifecycle(endpoint: Endpoint, tmp_path: pathlib.Path) -> None:
     assert endpoint.rows()[0][0] > 1
 
 
+def test_auth_lifecycle_openssh(endpoint: Endpoint, tmp_path: pathlib.Path) -> None:
+    if not shutil.which('ssh-keygen'):
+        pytest.skip('ssh-keygen not available')
+
+    keyfile = tmp_path / 'id_ed25519'
+    subprocess.run(
+        ['ssh-keygen', '-t', 'ed25519', '-N', '', '-f', str(keyfile), '-q'],
+        check=True,
+    )
+    parts = keyfile.with_name('id_ed25519.pub').read_text().split()
+    pubkey = f'{parts[0]} {parts[1]}'
+
+    res = endpoint.post(
+        action='auth-new', identity=IDENTITY, selector='ssh', pubkey=pubkey
+    )
+    assert res['result'] == 'success', res
+    challenge = endpoint.last_challenge()
+
+    patatt.KEYCACHE.pop(IDENTITY, None)
+    msg = email.message.EmailMessage()
+    msg.add_header('From', IDENTITY)
+    msg.add_header('Subject', 'b4-send-verify')
+    msg.add_header('Message-ID', b4.make_msgid())
+    msg.set_payload(f'verify:{challenge}\n', charset='utf-8')
+    signed = patatt.rfc2822_sign(
+        msg.as_bytes(policy=b4.emlpolicy),
+        config={
+            'identity': IDENTITY,
+            'selector': 'ssh',
+            'signingkey': f'openssh:{keyfile}',
+        },
+    ).decode()
+
+    res = endpoint.post(action='auth-verify', msg=signed)
+    assert res['result'] == 'success', res
+    assert endpoint.rows() == [(1, pubkey, None, 1)]
+
+
 def test_auth_new_replaces_pending_challenge(
     endpoint: Endpoint, tmp_path: pathlib.Path
 ) -> None:

---
base-commit: 106ec9d7f7a8d9da96812dbd76b66e936cb35ece
change-id: 20261228-openssh-web-auth-bbed5606b564

Best regards,
--  
Tom Fitzhenry <tom@tom-fitzhenry.me.uk>

