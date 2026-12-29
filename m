From: zengwenzheng <zengwenzheng@ncti-gba.cn>
Date: Wed, 30 Dec 2026 02:09:45 +0800
Subject: [PATCH] selftests: Honor O= when locating headers in standalone
 builds
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-khdr-v1-1-4880c8653e4f@ncti-gba.cn>
X-B4-Tracking: v=1; b=H4sIAGj3M2sC/yWM0QrCMBAEf6Xcs4E2rUX8FfEhl27NKUa5qyKU/
 ruJPs4ysysZVGB0bFZSvMXkkQt0u4ZiCvkCJ1Nh8q0fO9+37pYmdeDDuB9m7nkAFfWpmOXzuzm
 d/2wvviIuta0GB4NjDTmmOt2DZNq2Lw5g8gZ/AAAA
X-Change-ID: 20261230-khdr-eb8654fb3b4e
To: shuah@kernel.org, linux-kselftest@vger.kernel.org
Cc: thuth@redhat.com, mic@digikod.net, arnd@arndb.de
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798567789; l=2388;
 i=zengwenzheng@ncti-gba.cn; s=nctigba01; h=from:subject:message-id;
 bh=aglqTOskVplUEZOcvWseQJLhz/1M+oaomkmJtt08Cbo=;
 b=pLWdhKrtN5zgQxTGbTQbwtAeKDEsw9w+E7QPp7rZQsMrjSMtu2JjFu/odcRc+SLUrD6ts54SH
 UEBW2SB3IN2CiVVExwFZcUnpjbHrQ2Jswt+DPi2lHfmemfwt+f+JMlh
X-Developer-Key: i=zengwenzheng@ncti-gba.cn; a=ed25519;
 pk=mzZOBwIIcXrlIx91GE+d+0VlVsFSE6X9j6CF09cRh+8=
X-Endpoint-Received: by B4 Relay for zengwenzheng@ncti-gba.cn/nctigba01 with auth_id=2044
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Building a test collection directly skips the selftests Makefile,
which normally exports KHDR_INCLUDES. The fallback in lib.mk always
looks in the source tree, even when the kernel headers were built
in a separate output directory.

For example, after building arm64 headers with O=../build, running
make -C tools/testing/selftests/vDSO O=../build ARCH=arm64 with an
aarch64 cross compiler can pick up the toolchain's older headers.
The assembler then rejects C typedefs in vgetrandom-chacha.S.

Use the command-line O= or the KBUILD_OUTPUT environment variable
to locate the headers, resolving relative paths from the kernel
source root. Keep an explicit KHDR_INCLUDES unchanged.

Developed with assistance from OpenAI Codex.

Reported-by: Arnd Bergmann <arnd@arndb.de>
Closes: https://lore.kernel.org/r/33492528-ecd8-444b-a42d-d084857a57cd@app.fastmail.com/
Signed-off-by: zengwenzheng <zengwenzheng@ncti-gba.cn>
---
I reproduced the assembler failure with aarch64-linux-gnu-gcc 11.4.
vdso_test_chacha now builds with both absolute and relative O= paths
and with KBUILD_OUTPUT. It also builds and passes on x86_64.

Two other arm64 vDSO targets, vdso_test_correctness and
vdso_test_getrandom, fail with the same diagnostics before and after
this change in my environment.
---
 tools/testing/selftests/lib.mk | 12 +++++++++++-
 1 file changed, 11 insertions(+), 1 deletion(-)

diff --git a/tools/testing/selftests/lib.mk b/tools/testing/selftests/lib.mk
index 506cb26510e4..d0ab1b7e473b 100644
--- a/tools/testing/selftests/lib.mk
+++ b/tools/testing/selftests/lib.mk
@@ -75,7 +75,17 @@ MAKEFLAGS += --no-print-directory
 endif
 
 ifeq ($(KHDR_INCLUDES),)
-KHDR_INCLUDES := -isystem $(top_srcdir)/usr/include
+# Direct subdirectory builds bypass the selftests Makefile. Resolve
+# relative output paths from the kernel source root as it does.
+ifeq ($(origin O),command line)
+khdr_dir := $(O)
+else
+khdr_dir := $(KBUILD_OUTPUT)
+endif
+ifeq ($(filter /%,$(khdr_dir)),)
+khdr_dir := $(top_srcdir)/$(khdr_dir)
+endif
+KHDR_INCLUDES := -isystem $(abspath $(khdr_dir))/usr/include
 endif
 
 # In order to use newer items that haven't yet been added to the user's system

---
base-commit: ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7
change-id: 20261230-khdr-eb8654fb3b4e

Best regards,
--  
zengwenzheng <zengwenzheng@ncti-gba.cn>

