From: Gergely Szalay <gszalay@snap.com>
Date: Thu, 17 Dec 2026 19:07:03 +0100
Subject: [meta-selinux][PATCH v2] refpolicy: build file_contexts.bin
 without precompiled regexes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-lazy-regex-v2-1-9008b376917d@snap.com>
X-B4-Tracking: v=1; b=H4sIAMYkJGsC/yXMQQ6CMBBG4auQWTuJbQwSr0JYFPwHx2A1HTBVw
 t2tuvwW761kSAqjU7VSwlNN77HA7yoaLiGOYD0Xk9/72nnneArvFyeMyOykPoRGjoJGqASPBNH
 8m7Xd37b0Vwzz99DeMAc2TBqX3NG2fQCF8NSJfAAAAA==
X-Change-ID: 20261211-lazy-regex-1f64a8f7fe8f
To: Yi Zhao <yi.zhao@windriver.com>, 
 Joe MacDonald <joe.macdonald@siemens.com>, 
 yocto-patches@lists.yoctoproject.org
Cc: Chen Qi <chenqi_hycx@cetc.com.cn>, 
 Etienne Cordonnier <ecordonnier@snap.com>, 
 Gergely Szalay <gszalay@snap.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797530832; l=3288;
 i=gszalay@snap.com; s=20261217; h=from:subject:message-id;
 bh=1sc4YtiQYrTnm5xfMqA8D9mI0eCvwAaazgQ40psrDoM=;
 b=iDo9zXiFr0LL+5BAiYHCj7zTsabjNwdc8H2lAtq0KsKUfSbp4mfop2TKUKgqFVo5jSDhiCW6e
 hF3duJEg8X1DLfhTSJLVWnaS+lDHf5ucD8eAyFnDGBpOZgFD1ki488i
X-Developer-Key: i=gszalay@snap.com; a=ed25519;
 pk=9pzUENe633C8YgPjhGfa9/IRoRogS7vOHblGTqEWDec=
X-Endpoint-Received: by B4 Relay for gszalay@snap.com/20261217 with auth_id=1912
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

By default sefcontext_compile stores a precompiled PCRE2 regex for
every pattern in file_contexts.bin. When a process opens a file
labeling handle, libselinux deserializes all of them into private
heap memory up front, including the patterns that process never
matches against.

Pass -r to sefcontext_compile in the generated semanage.conf so that
the file context binaries are written without precompiled regexes.
libselinux then compiles each regex lazily, the first time a lookup
tests it. A daemon typically uses a small fraction of the patterns,
and compiling those few is cheaper than decoding all up front.

A malformed expression in an .fc file still fails the build: the
setfiles -q -c validation step that semodule -B runs inside
rebuild_policy compiles every regex before sefcontext_compile is
called.

Example from an aarch64 systemd image with libselinux 3.10 and an MLS
policy with 3977 file context patterns:

Anonymous memory per labeling process (private, from smaps):

  process           before     after      saved
  systemd (PID 1)   15.74 MB   13.91 MB   -1.83 MB
  systemd-udevd      8.29 MB    5.76 MB   -2.53 MB
  systemd-logind     4.94 MB    1.97 MB   -2.97 MB
  total             28.97 MB   21.64 MB   -7.33 MB

File context binaries (shared between processes, counted once):

  file                         before    after    saved
  file_contexts.bin            2.49 MB   254 KB   -2.24 MB
  file_contexts.homedirs.bin    229 KB    13 KB   - 216 KB
  total                        2.71 MB   267 KB   -2.45 MB

Regexes are compiled lazily at runtime instead of at build time. A
labeling process compiles only the few patterns it actually looks up,
which costs less than decoding every precompiled pattern at open, so
this is also faster.

CPU cost measured on the same system (Cortex-A55 at 2 GHz, pinned to one
core, 7 interleaved runs):

  workload                          before     after      delta
  selabel_open()                     8.7 ms     3.3 ms    -5.4 ms
  daemon-like, 1900 lookups         92.3 ms    82.2 ms   -10.1 ms

On the image above systemd-udevd used about 172 of the 3977 patterns:
roughly 1.2 ms of lazy compilation against about 5 ms of decoding
saved at open, so it comes out about 3.8 ms faster. This cost is paid
once per process, and again each time the process restarts.

AI-Generated: Uses Claude Code (claude-fable-5-2)
Signed-off-by: Gergely Szalay <gszalay@snap.com>
Reviewed-by: Etienne Cordonnier <ecordonnier@snap.com>
---
 recipes-security/refpolicy/refpolicy_common.inc | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/recipes-security/refpolicy/refpolicy_common.inc b/recipes-security/refpolicy/refpolicy_common.inc
index c9d752b..4bc03a7 100644
--- a/recipes-security/refpolicy/refpolicy_common.inc
+++ b/recipes-security/refpolicy/refpolicy_common.inc
@@ -254,7 +254,7 @@ args = -q -c \$@ \$<
 [end]
 [sefcontext_compile]
 path = ${STAGING_DIR_NATIVE}${sbindir_native}/sefcontext_compile
-args = \$@
+args = -r \$@
 [end]
 
 policy-version = ${POLICY_VERSION}

---
base-commit: 185de71bd59bf38e7d822e146536a992aa261032
change-id: 20261211-lazy-regex-1f64a8f7fe8f

Best regards,
--  
Gergely Szalay <gszalay@snap.com>

