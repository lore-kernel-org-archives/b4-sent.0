From: Gibson Bell <gibson@gibsonbell.com>
Date: Sun, 29 Nov 2026 22:07:34 -0500
Subject: [PATCH] docs: refcheck: handle Rustdoc srctree links
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-docs-refcheck-rustdoc-v1-1-09b05e09a714@gibsonbell.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yWMQQqDQAxFryJZN9AMKp1eRbrQmNa0oDIZRRDvb
 tou3+e/t4NJUjG4FzskWdV0Gh3oUgAP7fgS1N4ZwjXURCFiP7FhkicPwh9Mi2VfMFZEHOsbSRn
 B3dkfuv26zePPtnRv4fyNwXGc28xvk3kAAAA=
X-Change-ID: 20261129-docs-refcheck-rustdoc-9511c9681e49
To: Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-doc@vger.kernel.org, Gibson Bell <gibson@gibsonbell.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796008081; l=2709;
 i=gibson@gibsonbell.com; s=linux-kernel; h=from:subject:message-id;
 bh=emq3ZYKPNahT/BN0aDSDo8mEirYIq68MjZ2RbFMxejg=;
 b=x6ZwB2N7CGjVQ5A0kG6Ytly7IwB9aD+Vth6L1aa6ry6HCLpPsfqpPfxjVGWlVpuAbKMokVYFe
 5sdsA4BDNAOCAlfLPwBehe7lwckAv7kSYAYNNb31xEFOR2bvnqXquat
X-Developer-Key: i=gibson@gibsonbell.com; a=ed25519;
 pk=9ReweI7XAGgipcu8TGu8iwDZKJdI4tmRA0JeLA9jUjc=
X-Endpoint-Received: by B4 Relay for gibson@gibsonbell.com/linux-kernel with auth_id=1690
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The reference checker reports a broken link in ordering.rs even
though the linked LKMM explanation exists. Rustdoc's srctree/
prefix refers to the root of the kernel source tree.

Resolve these links from the source root and exclude missing
Rustdoc targets from the auto-fix candidates.

Running the checker before and after the change removes only
the false warning in ordering.rs.

Fixes: b638c9bc4710 ("rust: sync: atomic: Add ordering annotation types")
Signed-off-by: Gibson Bell <gibson@gibsonbell.com>
---
Tested on macOS against v7.4-rc5. Only the false warning
in ordering.rs disappears.

ChatGPT helped investigate the warning, prepare the fix,
and test edge cases.
---
 tools/docs/documentation-file-ref-check | 29 +++++++++++++++++++----------
 1 file changed, 19 insertions(+), 10 deletions(-)

diff --git a/tools/docs/documentation-file-ref-check b/tools/docs/documentation-file-ref-check
index 93b53f3a5..57e91c0f3 100755
--- a/tools/docs/documentation-file-ref-check
+++ b/tools/docs/documentation-file-ref-check
@@ -140,15 +140,23 @@ while (<IN>) {
 		# Discard some build examples from Documentation/target/tcm_mod_builder.rst
 		next if ($fulref =~ m,mnt/sdb/lio-core-2.6.git/Documentation/target,);
 
-		# Check if exists, evaluating wildcards
-		next if (grep -e, glob("$ref $fulref"));
-
-		# Accept relative Documentation paths for tools/
-		if ($f =~ m/tools/) {
-			my $path = $f;
-			$path =~ s,(.*)/.*,$1,;
-			$path =~ s,testing/selftests/bpf,bpf/bpftool,;
-			next if (grep -e, glob("$path/$ref $path/../$ref $path/$fulref"));
+		# Rustdoc links prefixed with srctree/ start at the source root.
+		my $rustdoc = $f =~ m/\.rs$/ &&
+			      $fulref =~ m,(?:^|\]\()srctree/(.*)$,;
+		if ($rustdoc) {
+			next if (-e $1);
+			$fulref = "srctree/$1";
+		} else {
+			# Check if exists, evaluating wildcards
+			next if (grep -e, glob("$ref $fulref"));
+
+			# Accept relative Documentation paths for tools/
+			if ($f =~ m/tools/) {
+				my $path = $f;
+				$path =~ s,(.*)/.*,$1,;
+				$path =~ s,testing/selftests/bpf,bpf/bpftool,;
+				next if (grep -e, glob("$path/$ref $path/../$ref $path/$fulref"));
+			}
 		}
 
 		# Discard known false-positives
@@ -156,7 +164,8 @@ while (<IN>) {
 			next if ($false_positives{$f} eq $fulref);
 		}
 
-		if ($fix) {
+		# Auto-fixing only $ref would corrupt source-tree-relative links.
+		if ($fix && !$rustdoc) {
 			if (!($ref =~ m/(scripts|Kconfig|Kbuild)/)) {
 				$broken_ref{$ref}++;
 			}

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261129-docs-refcheck-rustdoc-9511c9681e49

Best regards,
--  
Gibson Bell <gibson@gibsonbell.com>

