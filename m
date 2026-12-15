From: Zijie Zhao <zzjas98@gmail.com>
Date: Tue, 15 Dec 2026 16:02:33 -0600
Subject: [PATCH] ecryptfs: free the key tfm when key cipher setup fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-kbug-l3443-v1-1-d9920b737eef@gmail.com>
X-B4-Tracking: v=1; b=H4sIAPi4IWsC/yXMSw5AMBRA0a00b6yJfny3IgY+Dw8paRGJ2Ltie
 Ab3XuDQEjrI2QUWD3K0GA8RMGiGyvTIqfUGGcpYSBHxqd57PiutFQ9Vl4lYp1WiFfhgtdjR+c2
 K8rfb6xGb7T3AfT99LOHsbgAAAA==
X-Change-ID: 20261215-kbug-l3443-03f91648a743
To: Tyler Hicks <code@tyhicks.com>
Cc: Michael Halcrow <mhalcrow@us.ibm.com>, Andrew Morton <akpm@osdl.org>, 
 ecryptfs@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797372152; l=1574;
 i=zzjas98@gmail.com; s=20261209; h=from:subject:message-id;
 bh=vVOwM3YTZD7UCtJF8K5ybzl6rT4OXx4Rxs2b0BYWkxs=;
 b=tOmBRRBAHViFlLwKYKZDw3RVWYo6c3p2t0FXwFsOg+HARHW7DnFihK4gR1w6hWL6rouyenFFw
 sfjWuc3w1DaAfGsVVuCEx3VQNaZsme6IsrEe4Uz6BaSmWAelLQiW5Nw
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=HjBxYGLAafapgD/ZkFAPuZPQft4Em3KsG+24pbfhdm4=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261209 with auth_id=1816
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ecryptfs_process_key_cipher() returns with the skcipher still
allocated when crypto_skcipher_setkey() fails, for example on a mount
with an ecryptfs_key_bytes value the cipher rejects. The error path in
ecryptfs_add_new_key_tfm() frees only the ecryptfs_key_tfm container,
so each such failed mount leaks the tfm. Free it there.

Found by a static analysis tool.

Fixes: f4aad16adfb8 ("eCryptfs: add key list structure; search keyring")
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1): fs/ecryptfs/crypto.o; no
  new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 fs/ecryptfs/crypto.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/fs/ecryptfs/crypto.c b/fs/ecryptfs/crypto.c
index e67119b6029c..0aab5ef6a5fe 100644
--- a/fs/ecryptfs/crypto.c
+++ b/fs/ecryptfs/crypto.c
@@ -1520,6 +1520,7 @@ ecryptfs_add_new_key_tfm(struct ecryptfs_key_tfm **key_tfm, char *cipher_name,
 		printk(KERN_ERR "Error attempting to initialize key TFM "
 		       "cipher with name = [%s]; rc = [%d]\n",
 		       tmp_tfm->cipher_name, rc);
+		crypto_free_skcipher(tmp_tfm->key_tfm);
 		kmem_cache_free(ecryptfs_key_tfm_cache, tmp_tfm);
 		if (key_tfm)
 			(*key_tfm) = NULL;

---
base-commit: 8f6626bd6594a78f454d02b27b74a580c890cab9
change-id: 20261215-kbug-l3443-03f91648a743

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>

