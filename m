From: Suchen Zhang <suz62063@gmail.com>
Date: Sun, 27 Dec 2026 12:22:41 +0000
Subject: [PATCH v3] selftests/exec: report binfmt_script failures via exit
 status
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-binfmt-script-v3-1-2e07f5234586@gmail.com>
X-B4-Tracking: v=1; b=H4sIABADMWsC/x3MPQ6DMAxA4asgz7VEw08lrlJ1cBIHPDQgG6FKE
 XdvYPyG9woYq7DB1BRQPsRkzRXdo4GwUJ4ZJVaDa934dG5ELzl9d7Sgsu04pEi9jx2FVwu12ZS
 T/O7f+1PtyRi9Ug7LdbkI5/kHSKGwiHYAAAA=
X-Change-ID: 20261226-binfmt-script-5fda4bd3ac70
To: Kees Cook <kees@kernel.org>
Cc: linux-kselftest@vger.kernel.org, Shuah Khan <shuah@kernel.org>, 
 linux-kernel@vger.kernel.org, linux-mm@kvack.org
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798374160; l=2718;
 i=suz62063@gmail.com; s=binfmt202612; h=from:subject:message-id;
 bh=sZKYN/Qrfgk55baB/R2K9EB78fdLObHM3ENOnD/BIHc=;
 b=LRMGYnavkX27H5CX3pT2eVy0c52nzRZmiVGp/6Dr7GdbdLYtdw6hlGXOOtZGVRI3nS9BB8bXr
 3txsLMLZjo5BOis08YZUbVlu437FOPIQPQJtxfPRyotvibWPgNESFFc
X-Developer-Key: i=suz62063@gmail.com; a=ed25519;
 pk=ojdwYkZb/Z38pvHVQNMNOqrNwRS6tTkUt4G+TsKT8cM=
X-Endpoint-Received: by B4 Relay for suz62063@gmail.com/binfmt202612 with auth_id=2007
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

binfmt_script.py prints a TAP plan, per-case results and a "# Totals"
line, but it always exits with status 0. The kselftest runner decides
pass or fail from the exit status, so a failing case is reported as
"ok" for the whole binfmt_script.py test.

The failure counter is also assigned rather than incremented, so the
"# Totals" line reports at most one failure no matter how many cases
fail.

Increment fail_num on every failing case and exit with status 1 when
any case failed.

Fixes: 99f5819bee67 ("selftests/exec: binfmt_script: Add the overall result line according to TAP")
Signed-off-by: Suchen Zhang <suz62063@gmail.com>
---
Changes in v3:
- Fix email line wrapping that prevented v2 from applying.
- No code changes from v2.
- Ran binfmt_script.py on Alpine Linux 6.12.115-0-virt (x86_64):
  all 27 cases passed, exit status 0. With two simulated failures,
  the script reported two failures and exited with status 1.
- v2: https://lore.kernel.org/all/CA+DUw0x7e99E6G4qF4gM5dPRGNz0Ufm5Pnn+bdSp5nj9qjn6QA@mail.gmail.com/

- Assisted-by: OpenAI Codex (GPT-6, exact build unknown)
  Prepared the message and verified the patch.
---
 tools/testing/selftests/exec/binfmt_script.py | 6 ++++--
 1 file changed, 4 insertions(+), 2 deletions(-)

diff --git a/tools/testing/selftests/exec/binfmt_script.py b/tools/testing/selftests/exec/binfmt_script.py
index 2c575a2c0eab4124ba5d508bd7a132d7fc39d5e9..93e4e8b3f184edbba899d3bd959fa1a0f26b52b9 100755
--- a/tools/testing/selftests/exec/binfmt_script.py
+++ b/tools/testing/selftests/exec/binfmt_script.py
@@ -86,12 +86,12 @@ def test(name, size, good=True, leading="", root="./", target="/perl",
         else:
             print("not ok %d - binfmt_script %s succeeded when it should have failed"
                   % (test_num, name))
-            fail_num = 1
+            fail_num += 1
     else:
         if good:
             print("not ok %d - binfmt_script %s failed when it should have succeeded (rc:%d)"
                   % (test_num, name, proc.returncode))
-            fail_num = 1
+            fail_num += 1
         else:
             print("ok %d - binfmt_script %s (correctly failed bad exec)"
                   % (test_num, name))
@@ -177,3 +177,5 @@ print("# Totals: pass:%d fail:%d xfail:0 xpass:0 skip:0 error:0" % (pass_num, fa
 if test_num != tests:
     raise ValueError("fewer binfmt_script tests than expected! (ran %d, expected %d"
                      % (test_num, tests))
+
+raise SystemExit(1 if fail_num else 0)

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261226-binfmt-script-5fda4bd3ac70

Best regards,
-- 
Suchen Zhang <suz62063@gmail.com>

