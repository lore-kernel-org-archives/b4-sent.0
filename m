From: Carroll Guertin <cguertin@lattice-sys.com>
Date: Fri, 11 Dec 2026 09:59:48 -0800
Subject: [PATCH 2/2] um: fail start_userspace() when the stub dies in
 seccomp mode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-uml-seccomp-dead-stub-v1-2-2e4f85966eb1@lattice-sys.com>
References: <20261211-uml-seccomp-dead-stub-v1-0-2e4f85966eb1@lattice-sys.com>
In-Reply-To: <20261211-uml-seccomp-dead-stub-v1-0-2e4f85966eb1@lattice-sys.com>
To: Richard Weinberger <richard@nod.at>, 
 Anton Ivanov <anton.ivanov@cambridgegreys.com>, 
 Johannes Berg <johannes@sipsolutions.net>
Cc: Benjamin Berg <benjamin@sipsolutions.net>, 
 Cong Wang <xiyou.wangcong@gmail.com>, linux-um@lists.infradead.org, 
 Carroll Guertin <cguertin@lattice-sys.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797011990; l=3740;
 i=cguertin@lattice-sys.com; s=20261210; h=from:subject:message-id;
 bh=AjoqFZGbr520mdawd2OhXHqqBfNoUn9CaILeP3cx3y0=;
 b=Qft/BQrWAl6ZYDmNwqQzUj6JcjVcWvY2E9nAmXC+VEaExk3Y0TQLZrw3stDfAq6umR/lgvewv
 Ba1B8uCYstlDXWGIc4qCEJY6rCPYGNfdNn6NgGiMwt3ynzdcytTnCce
X-Developer-Key: i=cguertin@lattice-sys.com; a=ed25519;
 pk=zuUN1EfRdGOhT9NGmmbpOspQGBTp0U4FuqDSCp7rU68=
X-Endpoint-Received: by B4 Relay for cguertin@lattice-sys.com/20261210 with auth_id=1829
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In seccomp mode, a stub that exits before it stops makes UML wait on
the futex forever, where ptrace mode fails the new mm with -EINVAL
("Could not create userspace mm"). There are two causes.

First, the stub is started with CLONE_VFORK, so clone() returns only
after the child has called execveat() or exited. If it exited, SIGCHLD
arrives before start_userspace() has stored the PID in mm_id->pid, so
mm_sigchld_irq() reaps the child without finding its mm, and nothing
wakes the futex. Pass CLONE_PARENT_SETTID so that the kernel stores the
PID before the child runs.

Second, when the death is noticed, wait_stub_done_seccomp() prints an
error and returns, but start_userspace() ignores it and returns 0 for
an mm that has no process. Return an error from
wait_stub_done_seccomp() and fail start_userspace() with it.

Fixes: 406d17c6c370 ("um: Implement kernel side of SECCOMP based process handling")
Signed-off-by: Carroll Guertin <cguertin@lattice-sys.com>
---
 arch/um/os-Linux/internal.h     |  2 +-
 arch/um/os-Linux/skas/process.c | 23 ++++++++++++++++-------
 2 files changed, 17 insertions(+), 8 deletions(-)

diff --git a/arch/um/os-Linux/internal.h b/arch/um/os-Linux/internal.h
index bac9fcc8c..b06223707 100644
--- a/arch/um/os-Linux/internal.h
+++ b/arch/um/os-Linux/internal.h
@@ -26,7 +26,7 @@ int timer_alarm_pending(void);
  * skas/process.c
  */
 void wait_stub_done(int pid);
-void wait_stub_done_seccomp(struct mm_id *mm_idp, int running, int wait_sigsys);
+int wait_stub_done_seccomp(struct mm_id *mm_idp, int running, int wait_sigsys);
 
 /*
  * smp.c
diff --git a/arch/um/os-Linux/skas/process.c b/arch/um/os-Linux/skas/process.c
index bca05a5a7..28ec7bdd2 100644
--- a/arch/um/os-Linux/skas/process.c
+++ b/arch/um/os-Linux/skas/process.c
@@ -147,7 +147,7 @@ void wait_stub_done(int pid)
 	fatal_sigsegv();
 }
 
-void wait_stub_done_seccomp(struct mm_id *mm_idp, int running, int wait_sigsys)
+int wait_stub_done_seccomp(struct mm_id *mm_idp, int running, int wait_sigsys)
 {
 	struct stub_data *data = (void *)mm_idp->stack;
 	int ret;
@@ -236,7 +236,7 @@ void wait_stub_done_seccomp(struct mm_id *mm_idp, int running, int wait_sigsys)
 		goto out_kill;
 	}
 
-	return;
+	return 0;
 
 out_kill:
 	printk(UM_KERN_ERR "%s : failed to wait for stub, pid = %d, errno = %d\n",
@@ -244,6 +244,8 @@ void wait_stub_done_seccomp(struct mm_id *mm_idp, int running, int wait_sigsys)
 	/* This is not true inside start_userspace */
 	if (current_mm_id() == mm_idp)
 		fatal_sigsegv();
+
+	return -EINVAL;
 }
 
 extern unsigned long current_stub_stack(void);
@@ -474,10 +476,15 @@ int start_userspace(struct mm_id *mm_id)
 	if (using_seccomp)
 		proc_data->futex = FUTEX_IN_CHILD;
 
-	mm_id->pid = clone(userspace_tramp, (void *) sp,
-		    CLONE_VFORK | CLONE_VM | SIGCHLD,
-		    (void *)&tramp_data);
-	if (mm_id->pid < 0) {
+	/*
+	 * With CLONE_VFORK, clone() only returns after the child has called
+	 * execveat() or exited. Use CLONE_PARENT_SETTID so that the PID is
+	 * stored before the child runs and the SIGCHLD handler can find the
+	 * mm if the child dies early.
+	 */
+	if (clone(userspace_tramp, (void *)sp,
+		  CLONE_VFORK | CLONE_VM | CLONE_PARENT_SETTID | SIGCHLD,
+		  (void *)&tramp_data, &mm_id->pid) < 0) {
 		err = -errno;
 		printk(UM_KERN_ERR "%s : clone failed, errno = %d\n",
 		       __func__, errno);
@@ -485,7 +492,9 @@ int start_userspace(struct mm_id *mm_id)
 	}
 
 	if (using_seccomp) {
-		wait_stub_done_seccomp(mm_id, 1, 1);
+		err = wait_stub_done_seccomp(mm_id, 1, 1);
+		if (err)
+			goto out_kill;
 	} else {
 		do {
 			CATCH_EINTR(n = waitpid(mm_id->pid, &status,

-- 
2.43.0

