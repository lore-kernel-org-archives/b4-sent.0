From: Carroll Guertin <cguertin@lattice-sys.com>
Date: Thu, 10 Dec 2026 14:57:43 -0800
Subject: [PATCH] um: retry stub memfd creation without MFD_EXEC on EINVAL
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-uml-mfdexec-v1-1-3a98b57a5338@lattice-sys.com>
X-B4-Tracking: v=1; b=H4sIAGYuG2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0MD3dLcHN3ctJTUitRkXYM0g7TE1FQTC4s0QyWgjoKi1LTMCrBp0bE
 QfnFpUlZqcgnICKXaWgBVu+pnbwAAAA==
X-Change-ID: 20261210-uml-mfdexec-0f0faee488f1
To: Richard Weinberger <richard@nod.at>, 
 Anton Ivanov <anton.ivanov@cambridgegreys.com>, 
 Johannes Berg <johannes@sipsolutions.net>
Cc: Benjamin Berg <benjamin@sipsolutions.net>, linux-um@lists.infradead.org, 
 Carroll Guertin <cguertin@lattice-sys.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796943474; l=4488;
 i=cguertin@lattice-sys.com; s=20261210; h=from:subject:message-id;
 bh=/rzZe0xksZZwRYXaKrFL3ZtNrDZH1WjbMBZfHPyDEBs=;
 b=4xgt3WkvjpsEUgX3gNPqiHB0IEzScPWmYFW69HSn3GavuDgjs5iZhJf91hW+OuPuiTBIOxYsF
 +Duv4JrmikhATL3SKdvjbXG4iXWzeLWfEnWOkVZYLfSoDq9vPquP18K
X-Developer-Key: i=cguertin@lattice-sys.com; a=ed25519;
 pk=zuUN1EfRdGOhT9NGmmbpOspQGBTp0U4FuqDSCp7rU68=
X-Endpoint-Received: by B4 Relay for cguertin@lattice-sys.com/20261210 with auth_id=1829
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit 32e8eaf263d9 ("um: use execveat to create userspace
MMs"), UML creates the memfd for its userspace stub with MFD_EXEC.
Hosts that do not know that flag, Linux before 6.3 and gVisor, reject
it with EINVAL. UML then writes the stub to an unlinked temporary file
instead, which cannot be sealed, and prints "Could not create
executable memfd, using temporary file!" on every boot.

A memfd is executable on those hosts without the flag, so retry
without MFD_EXEC on EINVAL. EINVAL can also come from a seccomp filter
on a newer host, where vm.memfd_noexec=1 or 2 makes the flagless memfd
non-executable, so keep the retried memfd only if it has the owner
execute bit and use the temporary file otherwise.

This is a cleanup: UML already ran on these hosts through the
temporary-file fallback.

Signed-off-by: Carroll Guertin <cguertin@lattice-sys.com>
---
Testing: a KUnit kernel holding KUnit's own tests and the usercopy
tests (which create a userspace mm and so start the stub), in UML's
ptrace and seccomp modes, without and with this patch, and with the
retry alone (no execute-bit check), on 17e6e84b2d0a. The runs without
gVisor were on an x86_64 Linux 6.12 VM as an unprivileged user, the
gVisor ones on an x86_64 Linux 6.18 host. Every run passed all 75
tests (73 pass, 2 skip) unless stated:

 - No filter: the first memfd_create() succeeds; no message in all
   three.
 - A seccomp filter answering EINVAL to MFD_EXEC: without the patch,
   the message above; with it, and with the retry alone, no message.
 - vm.memfd_noexec=2 (MFD_EXEC refused with EACCES): the message, so
   the temporary file, in all three.
 - The EINVAL filter with vm.memfd_noexec=1 and with =2: the message
   without the patch and with it. With the retry alone, no message:
   the non-executable memfd is kept and the stub does not start. In
   ptrace mode the four usercopy tests fail ("Could not create
   userspace mm"); in seccomp mode the kernel stops in the first of
   them until KUnit's 120 s timeout.
 - gVisor (runsc release-20261116.0): without the patch, the message;
   with it, and with the retry alone, no message. gVisor's strace of
   the patched kernel shows memfd_create(0x13) fail with EINVAL,
   memfd_create(0x3) succeed with mode 0777, F_ADD_SEALS succeed and
   the stub executed from /memfd:uml-userspace.

vm.memfd_noexec was set inside a private pid namespace, where Linux
6.3 and later scope it; the host's value stayed 0.

It was not tested on a real host older than 6.3: the seccomp filter
imitates only its answer to this one call.

Claude Code (model Claude Opus 5.5) wrote the change, the changelog
and the test scripts; the tests themselves are upstream KUnit's. I
asked it to find out what UML needs to run KUnit inside gVisor, then to
prepare this change for upstream. Claude Fable 5.2, GPT-6 Astra
(through Codex) and Microsoft MAI Code 2 (through GitHub Copilot)
reviewed a first version, which retried without checking the result;
all three found the seccomp filter case the check now covers. I
reviewed the change and the test logs.
---
 arch/um/os-Linux/skas/process.c | 18 ++++++++++++++++++
 1 file changed, 18 insertions(+)

diff --git a/arch/um/os-Linux/skas/process.c b/arch/um/os-Linux/skas/process.c
index bca05a5a7..b25b098f5 100644
--- a/arch/um/os-Linux/skas/process.c
+++ b/arch/um/os-Linux/skas/process.c
@@ -369,6 +369,24 @@ static int __init init_stub_exe_fd(void)
 	stub_exe_fd = memfd_create("uml-userspace",
 				   MFD_EXEC | MFD_CLOEXEC | MFD_ALLOW_SEALING);
 
+	/*
+	 * Hosts that do not know MFD_EXEC (Linux before 6.3, gVisor) reject
+	 * it with EINVAL, and their memfds are executable without it. EINVAL
+	 * can also come from a seccomp filter on a newer host, where
+	 * vm.memfd_noexec can make the retry non-executable: check for that.
+	 */
+	if (stub_exe_fd < 0 && errno == EINVAL) {
+		struct stat st;
+
+		stub_exe_fd = memfd_create("uml-userspace",
+					   MFD_CLOEXEC | MFD_ALLOW_SEALING);
+		if (stub_exe_fd >= 0 &&
+		    (fstat(stub_exe_fd, &st) < 0 || !(st.st_mode & 0100))) {
+			close(stub_exe_fd);
+			stub_exe_fd = -1;
+		}
+	}
+
 	if (stub_exe_fd < 0) {
 		printk(UM_KERN_INFO "Could not create executable memfd, using temporary file!");
 

---
base-commit: 17e6e84b2d0a9fe8d44fb3bf491cfea0729ebc19
change-id: 20261210-uml-mfdexec-0f0faee488f1

Best regards,
--  
Carroll Guertin <cguertin@lattice-sys.com>

