From: Zijie Zhao <zzjas98@gmail.com>
Date: Wed, 16 Dec 2026 16:39:48 -0600
Subject: [PATCH] hexagon: Check for allocation failure in pgd_alloc()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-kbug-l2992-v1-1-e887a09be428@gmail.com>
X-B4-Tracking: v=1; b=H4sIADMTI2sC/yXMQQ5AMBBA0avIrDVpJ9GkriIW1JRBSlpEIu6uW
 L7F/xdECkwRyuyCQAdHXnyCyjOwQ+N7EtwlA0rUCpUWU7v3YkZjUMgCHWIjyRkDKVgDOT6/WVX
 /jns7kt3eA9z3A4yKDE5uAAAA
X-Change-ID: 20261216-kbug-l2992-052f22a0ef99
To: Brian Cain <bcain@kernel.org>
Cc: Arnd Bergmann <arnd@arndb.de>, linux-hexagon@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797460787; l=1440;
 i=zzjas98@gmail.com; s=20261209; h=from:subject:message-id;
 bh=SpJ5smtG3dCRoJ6KzErUxMdlzThlW0Wb4OOipwJblBI=;
 b=B1ShzB4ppdjFVL30TR6m/cK3uN2Xr4xBXXPUEP/VpemmGBvT//By9FYOosoX4r8kq3B56kea1
 8IwExigF1ipD6UjdVcDgWwl7v/7M82Yt4e7klIugJ7p2QRPVN04qhs6
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=HjBxYGLAafapgD/ZkFAPuZPQft4Em3KsG+24pbfhdm4=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261209 with auth_id=1816
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

pgd_alloc() copies swapper_pg_dir into the page returned by
__pgd_alloc() without checking it for NULL. When the allocation fails
during fork() or exec(), this writes through a NULL pointer.

Return NULL if the allocation fails, so that mm_alloc_pgd() returns
-ENOMEM.

Found by a static analysis tool.

Fixes: a7e79840991e ("Hexagon: Add page table header files & etc.")
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested only for hexagon (kernel/fork.o, clang 14 with the
  minimum-version check bypassed); not run on hardware.
- checkpatch.pl --strict: no errors or warnings.
---
 arch/hexagon/include/asm/pgalloc.h | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/arch/hexagon/include/asm/pgalloc.h b/arch/hexagon/include/asm/pgalloc.h
index 937a11ef4c33..20f639f214c7 100644
--- a/arch/hexagon/include/asm/pgalloc.h
+++ b/arch/hexagon/include/asm/pgalloc.h
@@ -23,6 +23,8 @@ static inline pgd_t *pgd_alloc(struct mm_struct *mm)
 	pgd_t *pgd;
 
 	pgd = __pgd_alloc(mm, 0);
+	if (!pgd)
+		return NULL;
 
 	/*
 	 * There may be better ways to do this, but to ensure

---
base-commit: 7e1392a42ea288d70a266f6553fe06f57f8647ea
change-id: 20261216-kbug-l2992-052f22a0ef99

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>

