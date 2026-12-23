From: James Sawyer <james@jamessawyer.co.uk>
Date: Wed, 23 Dec 2026 12:14:44 +0000
Subject: [PATCH] csky: abiv1: do not make the alignment sysctls
 world-writable
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-csky-alignment-sysctl-perm-v1-1-c17b39526fdc@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMwQ6CMAwA0F8hPduEbckS+RXjYdQOizDJOo2E8
 O9OPL7L20A5Cyt0zQaZ36LyTBXm1ADdQxoY5VYNtrXeWOuQ9LFimGRIM6eCuiqVCRfOMzofoyf
 TOhPOUIMlc5TPkV+uf+urH5nKb4R9/wJv5xBdfgAAAA==
X-Change-ID: 20261223-csky-alignment-sysctl-perm-36ff6c1031a9
To: Guo Ren <guoren@kernel.org>, Arnd Bergmann <arnd@arndb.de>
Cc: linux-csky@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798028084; l=2195;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=PqG0RGQspsdyba0Ci8bAiLeH4g2kkxPPu9aK6b1SaQ8=;
 b=1jRhzIKdMd01uWHy10E+TzC8lHmi35qeApRKTYd2TlvpqQKm9drDlA90n424IN0lXpapDYWkZ
 njDFzY5whW5CNPrZC3FAOtCnGEXLAJDP58JCMkXOHIJPWjgl2obm54o
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The four sysctls under /proc/sys/csky/csky_alignment are mode 0666, so
any local user can change system-wide policy:

 - kernel_enable=0 stops the kernel fixing up its own unaligned
   accesses; csky_alignment() then prints an alert and kills the
   current task with make_task_dead(SIGKILL) unless an exception table
   entry covers the access.
 - user_enable=0 makes every process on the system get SIGBUS on an
   unaligned access instead of having it emulated.
 - kernel_count and user_count can be reset or set to any value.

Make them 0644 so only root can change them.

Fixes: 081860b970ad ("csky: Exception handling and mm-fault")
Fixes: c7e6f0e99227 ("csky: Support kernel non-aligned access")
Cc: stable@vger.kernel.org
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
Found while auditing other-writable kernel interfaces with LLM
assistance; verified by reading the source.
---
 arch/csky/abiv1/alignment.c | 8 ++++----
 1 file changed, 4 insertions(+), 4 deletions(-)

diff --git a/arch/csky/abiv1/alignment.c b/arch/csky/abiv1/alignment.c
index aee904833dec..d84e10f7b9d1 100644
--- a/arch/csky/abiv1/alignment.c
+++ b/arch/csky/abiv1/alignment.c
@@ -305,28 +305,28 @@ static const struct ctl_table alignment_tbl[] = {
 		.procname = "kernel_enable",
 		.data = &align_kern_enable,
 		.maxlen = sizeof(align_kern_enable),
-		.mode = 0666,
+		.mode = 0644,
 		.proc_handler = &proc_dointvec
 	},
 	{
 		.procname = "user_enable",
 		.data = &align_usr_enable,
 		.maxlen = sizeof(align_usr_enable),
-		.mode = 0666,
+		.mode = 0644,
 		.proc_handler = &proc_dointvec
 	},
 	{
 		.procname = "kernel_count",
 		.data = &align_kern_count,
 		.maxlen = sizeof(align_kern_count),
-		.mode = 0666,
+		.mode = 0644,
 		.proc_handler = &proc_dointvec
 	},
 	{
 		.procname = "user_count",
 		.data = &align_usr_count,
 		.maxlen = sizeof(align_usr_count),
-		.mode = 0666,
+		.mode = 0644,
 		.proc_handler = &proc_dointvec
 	},
 };

---
base-commit: 6628e7d4c6b25c8d18f1345e3a20d21829aae7e4
change-id: 20261223-csky-alignment-sysctl-perm-36ff6c1031a9

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

