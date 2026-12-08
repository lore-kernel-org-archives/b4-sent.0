From: Zijie Zhao <zzjas98@gmail.com>
Date: Tue, 08 Dec 2026 12:57:25 -0600
Subject: [PATCH] fs/ntfs3: drop reachable __builtin_unreachable() in
 ni_read_frame()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-kbug-l1980-v1-1-b4191c0d8d6f@gmail.com>
X-B4-Tracking: v=1; b=H4sIABVTGGsC/yXMTQ5AMBBA4avIrDXpNH7KVcSCGgyCtIhE3F2x/
 BbvXeDIMjnIgwssHex4mT0wDMD01dyR4MYblFQJKqnFWO+dmDDTUkSRjrFNY6ORwAerpZbPb1a
 Uv91eD2S29wD3/QCVMysXbgAAAA==
X-Change-ID: 20261208-kbug-l1980-44851f75c81e
To: Konstantin Komarov <almaz.alexandrovich@paragon-software.com>
Cc: ntfs3@lists.linux.dev, linux-kernel@vger.kernel.org, 
 Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796756245; l=1472;
 i=zzjas98@gmail.com; s=20261126; h=from:subject:message-id;
 bh=osxKqrbPMjtyK5XsAA87qldhA6S445gPBPaPH33Y9CQ=;
 b=Kyutm9Dy5wxWDAKykEkUv0u6BdR72yqEMYMjJLTohxZ1hs/Qwi4nV69IItYlcLQKNFDZnhc/2
 YmDp0VQZS5hC56Gmh4LDTgZPwxH74aLdrb9hNPUKnAKeHMmEIuWeRDw
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=JH1SXIjc6vLfCjl6NzH9q8FTNJnOj4FyHWYhz1uELOE=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261126 with auth_id=1645
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Inconsistent compression flags on two unnamed $DATA attributes can make
ntfs3 take the compressed read path for an uncompressed attribute.
ni_read_frame() then reaches its final else branch, which is marked
__builtin_unreachable(): undefined behaviour. With GCC 11 on x86_64 the
is_attr_compressed() test is dropped and the attribute is handled as
LZNT-compressed. Remove the annotation so the read fails with -EINVAL.

Found by a static analysis tool.

Fixes: 4342306f0f0d ("fs/ntfs3: Add file operations and implementation")
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1): fs/ntfs3/frecord.o; no
  new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 fs/ntfs3/frecord.c | 1 -
 1 file changed, 1 deletion(-)

diff --git a/fs/ntfs3/frecord.c b/fs/ntfs3/frecord.c
index 5e744b994e74..5b90b96fd80e 100644
--- a/fs/ntfs3/frecord.c
+++ b/fs/ntfs3/frecord.c
@@ -2455,7 +2455,6 @@ int ni_read_frame(struct ntfs_inode *ni, u64 frame_vbo, struct page **pages,
 		}
 		vbo_disk = frame_vbo;
 	} else {
-		__builtin_unreachable();
 		err = -EINVAL;
 		goto out1;
 	}

---
base-commit: 6ad211033e3e31dbbc8c6c1b8a0949adc7ddf2e9
change-id: 20261208-kbug-l1980-44851f75c81e

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>

