From: Zijie Zhao <zzjas98@gmail.com>
Date: Wed, 16 Dec 2026 16:07:51 -0600
Subject: [PATCH] binfmt_flat: Zero the decompression buffer on MMU systems
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-kbug-l2907-v1-1-6a5b0fe7d0ec@gmail.com>
X-B4-Tracking: v=1; b=H4sIALYLI2sC/yXMQQ5AMBBA0avIrDVpR1LhKmLR1mAQpEUk4u6K5
 Vv8f0EgzxSgTC7wdHDgZY5QaQKuN3NHgptoQIlaodJitHsnJixkLrQtnNQGjaIMYrB6avn8ZlX
 9O+x2ILe9B7jvB3DWABBuAAAA
X-Change-ID: 20261216-kbug-l2907-6b9c06a2a1e3
To: Kees Cook <kees@kernel.org>
Cc: Alexander Viro <viro@zeniv.linux.org.uk>, 
 Christian Brauner <brauner@kernel.org>, Jan Kara <jack@suse.cz>, 
 Greg Ungerer <gerg@linux-m68k.org>, Nicolas Pitre <nico@fluxnic.net>, 
 linux-fsdevel@vger.kernel.org, linux-mm@kvack.org, 
 linux-kernel@vger.kernel.org, Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797458870; l=1982;
 i=zzjas98@gmail.com; s=20261209; h=from:subject:message-id;
 bh=BZ9r2iCX05zIxFb0gDihy+RtxIYqGP6fM2nP58KdQOk=;
 b=wuqtQKRDqsBF7jn5Jwucrqj3brG/SWAgSlsOwaQS3MaWCE/vW77a6maJ1ztupsByXWVQ7iuXS
 t3EY6RKkAGLCPMveNNSUkD1yLovJAdQ9efj3ypUpSfv6u1dkrKHZ7RC
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=HjBxYGLAafapgD/ZkFAPuZPQft4Em3KsG+24pbfhdm4=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261209 with auth_id=1816
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On MMU systems load_flat_file() decompresses ZFLAT binaries into a
vmalloc() buffer and copies the full size given in the header to user
space. decompress_exec() does not fail when the stream ends early, so
the rest of the buffer, stale kernel memory, ends up in the text and
data of the new process.

Allocate the buffer with vzalloc() so that the missing part reads as
zeroes, as it does on NOMMU.

Found by a static analysis tool.

Fixes: 472f95f32d5a ("binfmt_flat: allow compressed flat binary format to work on MMU systems")
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Not compiled: fs/binfmt_flat.o (does not build with allmodconfig on
  x86_64 even without the patch; it likely needs another architecture).
- checkpatch.pl --strict: no errors or warnings.
---
 fs/binfmt_flat.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/fs/binfmt_flat.c b/fs/binfmt_flat.c
index b5b5ca1a44f7..99dade454c42 100644
--- a/fs/binfmt_flat.c
+++ b/fs/binfmt_flat.c
@@ -633,7 +633,7 @@ static int load_flat_file(struct linux_binprm *bprm,
 			 */
 			long unz_text_len = text_len - sizeof(struct flat_hdr);
 			long unz_len = unz_text_len + full_data;
-			char *unz_data = vmalloc(unz_len);
+			char *unz_data = vzalloc(unz_len);
 			if (!unz_data) {
 				result = -ENOMEM;
 			} else {
@@ -655,7 +655,7 @@ static int load_flat_file(struct linux_binprm *bprm,
 				result = decompress_exec(bprm, text_len, (char *) datapos,
 						 full_data, 0);
 #else
-				char *unz_data = vmalloc(full_data);
+				char *unz_data = vzalloc(full_data);
 				if (!unz_data) {
 					result = -ENOMEM;
 				} else {

---
base-commit: b36b990c50b1f581b9a7f35ae256f5542415fa69
change-id: 20261216-kbug-l2907-6b9c06a2a1e3

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>

