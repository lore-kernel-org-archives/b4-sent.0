From: Carroll Guertin <cguertin@lattice-sys.com>
Date: Fri, 11 Dec 2026 09:59:47 -0800
Subject: [PATCH 1/2] um: remove the mm from mm_list when init_new_context()
 fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-uml-seccomp-dead-stub-v1-1-2e4f85966eb1@lattice-sys.com>
References: <20261211-uml-seccomp-dead-stub-v1-0-2e4f85966eb1@lattice-sys.com>
In-Reply-To: <20261211-uml-seccomp-dead-stub-v1-0-2e4f85966eb1@lattice-sys.com>
To: Richard Weinberger <richard@nod.at>, 
 Anton Ivanov <anton.ivanov@cambridgegreys.com>, 
 Johannes Berg <johannes@sipsolutions.net>
Cc: Benjamin Berg <benjamin@sipsolutions.net>, 
 Cong Wang <xiyou.wangcong@gmail.com>, linux-um@lists.infradead.org, 
 Carroll Guertin <cguertin@lattice-sys.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797011990; l=1126;
 i=cguertin@lattice-sys.com; s=20261210; h=from:subject:message-id;
 bh=MguGnMC3DMbNYa7pH8gZ4pbksINOt/kqot/dl2NMDvQ=;
 b=HoeA0CRBpoEpa/wu0PBnN7z3V7r2I99HJo5b/j6rwCQUOSwf0Z0Qyt8IqbTc2KDbtp2QZDH+t
 uEiwmt8IcmwC2CcpukuADhdmlrAB63vly9PYNcSJKRM+gNiBLhKe3+T
X-Developer-Key: i=cguertin@lattice-sys.com; a=ed25519;
 pk=zuUN1EfRdGOhT9NGmmbpOspQGBTp0U4FuqDSCp7rU68=
X-Endpoint-Received: by B4 Relay for cguertin@lattice-sys.com/20261210 with auth_id=1829
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

init_new_context() adds the new mm to mm_list before it calls
start_userspace(), so that the SIGCHLD handler can find the mm if its
stub dies. If start_userspace() fails, the error path frees the stub
data pages and returns the error, but leaves the mm on the list. The
caller then frees the mm, and the next list_add() to mm_list or the
next walk of it in mm_sigchld_irq() touches freed memory.

Take the mm off the list on the error path.

Fixes: 8420e08fe3a5 ("um: Track userspace children dying in SECCOMP mode")
Signed-off-by: Carroll Guertin <cguertin@lattice-sys.com>
---
 arch/um/kernel/skas/mmu.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/arch/um/kernel/skas/mmu.c b/arch/um/kernel/skas/mmu.c
index facb88d1e..f540c4bd7 100644
--- a/arch/um/kernel/skas/mmu.c
+++ b/arch/um/kernel/skas/mmu.c
@@ -97,6 +97,9 @@ int init_new_context(struct task_struct *task, struct mm_struct *mm)
 	return 0;
 
  out_free:
+	scoped_guard(spinlock_irqsave, &mm_list_lock)
+		list_del(&mm->context.list);
+
 	free_pages(new_id->stack, ilog2(STUB_DATA_PAGES));
  out:
 	return ret;

-- 
2.43.0

