From: Cristian <cristian.albert@protonmail.com>
Date: Fri, 01 Jan 2027 20:27:04 +0000
Subject: [PATCH] selftests/fuse: skip tests requiring unavailable libfuse3
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-lab-fuse-proton-v1-1-9460031e93d9@protonmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MQQqAIBBA0avErBtQwYSuEi2sxhoIFa0IxLsnL
 d/i/wKZElOGsSuQ6OHMwTfIvoP1sH4n5K0ZlFBGSCHxtAu6OxPGFK7gUSurrTLOCDdAq2Iix+9
 /nOZaPz1EdfdhAAAA
X-Change-ID: 20270101-lab-fuse-proton-52a5a27f70f6
To: Miklos Szeredi <miklos@szeredi.hu>, Shuah Khan <shuah@kernel.org>, 
 Amir Goldstein <amir73il@gmail.com>, Luis Henriques <luis@igalia.com>
Cc: Miklos Szeredi <mszeredi@redhat.com>, fuse-devel@lists.linux.dev, 
 linux-kselftest@vger.kernel.org, kernel test robot <lkp@intel.com>, 
 Cristian <cristian.albert@protonmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798835238; l=5000;
 i=cristian.albert@protonmail.com; s=20270101; h=from:subject:message-id;
 bh=/hrKZCHSUY8fdvKSvnjUxldo8lnqMyuAK8PsZTKGpU4=;
 b=RbcdlST5geFfCDzXWVpSMAkUn1e6s3KIrZX+CFDG2rLya4HJXDGO3bnOYquiTh2Na1e7y+MZO
 GpoEM4Oz0i1Aaqcm+5Um0aWkLvQBhrWc5f8OPPdyRfw8aURSQKlg6Yv
X-Developer-Key: i=cristian.albert@protonmail.com; a=ed25519;
 pk=RduYVGN0F18pntNlNbagePmLvugqbTQKX4m0OtHz0wY=
X-Endpoint-Received: by B4 Relay for cristian.albert@protonmail.com/20270101 with auth_id=2087
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The FUSE selftests currently apply libfuse3 compiler and linker
flags globally, including to tests that do not use the library.

This causes build failures when libfuse3 is unavailable for the
target architecture or when incompatible FUSE headers are found.

Restrict the library flags to the targets that require libfuse3.
Use a compile and link check to determine whether those targets
can be built, while keeping independent tests enabled.

Allow overriding pkg-config for cross-compilation environments
and preserve the existing fallback flags.

Build-tested on x86_64 with libfuse3 3.18.2, with incompatible
header selection, and with an s390x cross-compiler without target
libfuse3. Runtime tests were not performed.

ChatGPT assisted with analyzing the reported build failures,
designing the Makefile changes and suggesting validation steps.
The changes were applied and build-tested locally by the submitter.

Fixes: 1ee5d3698ee6 ("selftests/fuse: convert fusectl test to fuse3")
Fixes: c7d054ac8ee9 ("selftests/fuse: factor-out test fixture setup/teardown")
Reported-by: kernel test robot <lkp@intel.com>
Closes: https://lore.kernel.org/r/20261231031535.ehKgHylD-lkp@intel.com/
Closes: https://lore.kernel.org/r/20261231030050.Lpz3bZM4-lkp@intel.com/
Signed-off-by: Cristian <cristian.albert@protonmail.com>
---
 tools/testing/selftests/filesystems/fuse/Makefile | 50 ++++++++++++++++-------
 1 file changed, 36 insertions(+), 14 deletions(-)

diff --git a/tools/testing/selftests/filesystems/fuse/Makefile b/tools/testing/selftests/filesystems/fuse/Makefile
index f35a46204..0d00759b6 100644
--- a/tools/testing/selftests/filesystems/fuse/Makefile
+++ b/tools/testing/selftests/filesystems/fuse/Makefile
@@ -2,47 +2,69 @@
 
 CFLAGS += -Wall -O2 -g $(KHDR_INCLUDES)
 
-TEST_GEN_PROGS := fusectl_test test_syncfs
+TEST_GEN_PROGS := test_syncfs
 TEST_GEN_PROGS += write_extend_eof_test
 TEST_GEN_PROGS += unlink_reval_test
 TEST_GEN_PROGS += revive_removed_dir_test
 TEST_GEN_PROGS += invalidate_reval_test
 TEST_GEN_PROGS += atomic_open_test
 TEST_GEN_PROGS += writeback_short_write_test
-TEST_GEN_PROGS += fuse_acl_cache_test
-TEST_GEN_PROGS += fuse_symlink_cache_test
-TEST_GEN_PROGS += fuse_readdir_cache_test
-TEST_GEN_PROGS += fuse_readdir_long_name_test
-TEST_GEN_FILES := fuse_mnt
 
 include ../../lib.mk
-$(OUTPUT)/atomic_open_test: LDLIBS += -lpthread
 
+$(OUTPUT)/atomic_open_test: LDLIBS += -lpthread
 $(OUTPUT)/write_extend_eof_test: LDLIBS += -lpthread
 $(OUTPUT)/unlink_reval_test: LDLIBS += -lpthread
 $(OUTPUT)/revive_removed_dir_test: LDLIBS += -lpthread
 $(OUTPUT)/invalidate_reval_test: LDLIBS += -lpthread
 $(OUTPUT)/writeback_short_write_test: LDLIBS += -lpthread
 
-VAR_CFLAGS := $(shell pkg-config fuse3 --cflags 2>/dev/null)
+PKG_CONFIG ?= pkg-config
+
+VAR_CFLAGS := $(shell $(PKG_CONFIG) fuse3 --cflags 2>/dev/null)
 ifeq ($(VAR_CFLAGS),)
 VAR_CFLAGS := -D_FILE_OFFSET_BITS=64 -I/usr/include/fuse3
 endif
 
-VAR_LDLIBS := $(shell pkg-config fuse3 --libs 2>/dev/null)
+VAR_LDLIBS := $(shell $(PKG_CONFIG) fuse3 --libs 2>/dev/null)
 ifeq ($(VAR_LDLIBS),)
 VAR_LDLIBS := -lfuse3 -pthread
 endif
 
-CFLAGS += $(VAR_CFLAGS)
-LDLIBS += $(VAR_LDLIBS)
+# These tests require a usable libfuse3 for the target compiler.
+FUSE3_PROGS := $(addprefix $(OUTPUT)/,fusectl_test fuse_acl_cache_test \
+		fuse_symlink_cache_test fuse_readdir_cache_test \
+		fuse_readdir_long_name_test)
+FUSE3_FILES := $(OUTPUT)/fuse_mnt
+FUSE3_TARGETS := $(FUSE3_PROGS) $(FUSE3_FILES)
+
+HAVE_LIBFUSE3 := $(shell printf '%s\n' \
+	'_Static_assert(FUSE_MAJOR_VERSION == 3, "requires libfuse3");' \
+	'int main(int argc, char **argv) {' \
+	'  struct fuse_operations ops = { 0 };' \
+	'  return fuse_main(argc, argv, &ops, 0); }' | \
+	$(CC) $(CFLAGS) $(CPPFLAGS) $(VAR_CFLAGS) $(LDFLAGS) \
+	-DFUSE_USE_VERSION=31 -include fuse.h -x c - \
+	$(VAR_LDLIBS) -o /dev/null >/dev/null 2>&1 && echo y)
+
+ifeq ($(HAVE_LIBFUSE3),y)
+TEST_GEN_PROGS += $(FUSE3_PROGS)
+TEST_GEN_FILES += $(FUSE3_FILES)
+all: $(FUSE3_TARGETS)
+else
+all: skip-libfuse3
+
+.PHONY: skip-libfuse3
+skip-libfuse3:
+@echo "fuse: skipping tests that require libfuse3"
+endif
 
-$(OUTPUT)/fuse_mnt: CFLAGS += $(VAR_CFLAGS)
-$(OUTPUT)/fuse_mnt: LDLIBS += $(VAR_LDLIBS)
+$(FUSE3_TARGETS): CFLAGS += $(VAR_CFLAGS)
+$(FUSE3_TARGETS): LDLIBS += $(VAR_LDLIBS)
 
 $(OUTPUT)/fuse_acl_cache_test: fuse_common.c fuse_acl_cache_test.c
 $(OUTPUT)/fuse_symlink_cache_test: fuse_common.c fuse_symlink_cache_test.c
 $(OUTPUT)/fuse_readdir_cache_test: fuse_common.c fuse_readdir_cache_test.c
 $(OUTPUT)/fuse_readdir_long_name_test: fuse_common.c fuse_readdir_long_name_test.c
 
-EXTRA_CLEAN := fuse_common.o
+EXTRA_CLEAN := fuse_common.o $(FUSE3_TARGETS)

---
base-commit: f69035c81d74357401522b7e4275fa6d7f482a85
change-id: 20270101-lab-fuse-proton-52a5a27f70f6

Best regards,
-- 
Cristian <cristian.albert@protonmail.com>

