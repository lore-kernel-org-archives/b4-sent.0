From: Ackerley Tng <ackerleytng@google.com>
Date: Wed, 09 Dec 2026 08:38:42 -0800
Subject: [PATCH v2 2/9] selftests: binderfs: Drop test metadata plumbing
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-selftest-teardown-from-anywhere-v2-2-fa01689bdf1a@google.com>
References: <20261209-selftest-teardown-from-anywhere-v2-0-fa01689bdf1a@google.com>
In-Reply-To: <20261209-selftest-teardown-from-anywhere-v2-0-fa01689bdf1a@google.com>
To: Shuah Khan <shuah@kernel.org>, Kees Cook <kees@kernel.org>, 
 Andy Lutomirski <luto@amacapital.net>, Will Drewry <wad@chromium.org>, 
 Thomas Gleixner <tglx@kernel.org>, Ingo Molnar <mingo@redhat.com>, 
 Peter Zijlstra <peterz@infradead.org>, Darren Hart <dvhart@infradead.org>, 
 Davidlohr Bueso <dave@stgolabs.net>, 
 =?utf-8?q?Andr=C3=A9_Almeida?= <andrealmeid@igalia.com>, 
 Paolo Bonzini <pbonzini@redhat.com>, 
 Sean Christopherson <seanjc@google.com>, 
 David Matlack <dmatlack@google.com>, Alex Williamson <alex@shazbot.org>, 
 Kuniyuki Iwashima <kuniyu@google.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Chuck Lever <cel@kernel.org>, Jeff Layton <jlayton@kernel.org>, 
 NeilBrown <neil@brown.name>, Olga Kornievskaia <okorniev@redhat.com>, 
 Dai Ngo <Dai.Ngo@oracle.com>, Tom Talpey <tom@talpey.com>
Cc: linux-kselftest@vger.kernel.org, linux-kernel@vger.kernel.org, 
 kvm@vger.kernel.org, netdev@vger.kernel.org, linux-nfs@vger.kernel.org, 
 =?utf-8?q?Thomas_Wei=C3=9Fschuh?= <thomas.weissschuh@linutronix.de>, 
 =?utf-8?q?Thomas_Wei=C3=9Fschuh?= <linux@weissschuh.net>, 
 Ackerley Tng <ackerleytng@google.com>
X-Mailer: b4 0.17-dev
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796834577; l=4155;
 i=ackerleytng@google.com; s=20260225; h=from:subject:message-id;
 bh=cjstklsOQ3rvE5AiWpqZWbO0lEAbs7a++SLhbs8WHnI=;
 b=npMj4r8CjDPgb3oeetQioyRRUSiRG855LkSnFswwiE+1i2+gbpKRTuqAM7/gVI1H3Xba4+/9d
 AbySd3FUbSZCfxnOtUqXybKjtaDNmfAtbcVLO+z5brE/qD4ymf/YTkm
X-Developer-Key: i=ackerleytng@google.com; a=ed25519;
 pk=sAZDYXdm6Iz8FHitpHeFlCMXwabodTm7p8/3/8xUxuU=
X-Endpoint-Received: by B4 Relay for ackerleytng@google.com/20260225 with auth_id=649
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Now that the selftest harness tracks the active test metadata globally,
helper functions and worker threads no longer need the test metadata
pointer passed through function arguments or stashed in a separate
global variable.

Remove the now-unused thread metadata workaround (which otherwise
triggers an unused variable warning under -Wall) and drop the
unnecessary metadata parameters from the test helpers.

No functional change intended.

Signed-off-by: Ackerley Tng <ackerleytng@google.com>
---
 .../selftests/filesystems/binderfs/binderfs_test.c | 27 ++++++++++------------
 1 file changed, 12 insertions(+), 15 deletions(-)

diff --git a/tools/testing/selftests/filesystems/binderfs/binderfs_test.c b/tools/testing/selftests/filesystems/binderfs/binderfs_test.c
index cd82c89f558fd..93619cb2dff3d 100644
--- a/tools/testing/selftests/filesystems/binderfs/binderfs_test.c
+++ b/tools/testing/selftests/filesystems/binderfs/binderfs_test.c
@@ -36,7 +36,7 @@
 		fd = -EBADF;        \
 	}
 
-static void change_mountns(struct __test_metadata *_metadata)
+static void change_mountns(void)
 {
 	int ret;
 
@@ -53,7 +53,7 @@ static void change_mountns(struct __test_metadata *_metadata)
 	}
 }
 
-static int __do_binderfs_test(struct __test_metadata *_metadata)
+static int __do_binderfs_test(void)
 {
 	int fd, ret, saved_errno, result = 1;
 	size_t len;
@@ -68,7 +68,7 @@ static int __do_binderfs_test(struct __test_metadata *_metadata)
 		"transaction_report",
 	};
 
-	change_mountns(_metadata);
+	change_mountns();
 
 	EXPECT_NE(mkdtemp(binderfs_mntpt), NULL) {
 		TH_LOG("%s - Failed to create binderfs mountpoint",
@@ -292,7 +292,7 @@ static int write_id_mapping(enum idmap_type type, pid_t pid, const char *buf,
 	return 0;
 }
 
-static void change_userns(struct __test_metadata *_metadata, int syncfds[2])
+static void change_userns(int syncfds[2])
 {
 	int ret;
 	char buf;
@@ -322,7 +322,7 @@ static void change_userns(struct __test_metadata *_metadata, int syncfds[2])
 	}
 }
 
-static void change_idmaps(struct __test_metadata *_metadata, int syncfds[2], pid_t pid)
+static void change_idmaps(int syncfds[2], pid_t pid)
 {
 	int ret;
 	char buf;
@@ -355,10 +355,8 @@ static void change_idmaps(struct __test_metadata *_metadata, int syncfds[2], pid
 	close_prot_errno_disarm(syncfds[1]);
 }
 
-struct __test_metadata *_thread_metadata;
 static void *binder_version_thread(void *data)
 {
-	struct __test_metadata *_metadata = _thread_metadata;
 	int fd = PTR_TO_INT(data);
 	struct binder_version version = { 0 };
 	int ret;
@@ -404,8 +402,8 @@ TEST(binderfs_stress)
 		int i, j, k, nthreads;
 		pthread_attr_t attr;
 		pthread_t threads[DEFAULT_THREADS];
-		change_userns(_metadata, syncfds);
-		change_mountns(_metadata);
+		change_userns(syncfds);
+		change_mountns();
 
 		ASSERT_NE(mkdtemp(binderfs_mntpt), NULL) {
 			TH_LOG("%s - Failed to create binderfs mountpoint",
@@ -455,7 +453,6 @@ TEST(binderfs_stress)
 		if (nthreads > DEFAULT_THREADS)
 			nthreads = DEFAULT_THREADS;
 
-		_thread_metadata = _metadata;
 		pthread_attr_init(&attr);
 		for (k = 0; k < ARRAY_SIZE(fds); k++) {
 			for (i = 0; i < nthreads; i++) {
@@ -484,7 +481,7 @@ TEST(binderfs_stress)
 		exit(EXIT_SUCCESS);
 	}
 
-	change_idmaps(_metadata, syncfds, pid);
+	change_idmaps(syncfds, pid);
 
 	ret = wait_for_pid(pid);
 	ASSERT_EQ(ret, 0) {
@@ -497,7 +494,7 @@ TEST(binderfs_test_privileged)
 	if (geteuid() != 0)
 		SKIP(return, "Tests are not run as root. Skipping privileged tests");
 
-	if (__do_binderfs_test(_metadata))
+	if (__do_binderfs_test())
 		SKIP(return, "The Android binderfs filesystem is not available");
 }
 
@@ -520,13 +517,13 @@ TEST(binderfs_test_unprivileged)
 	}
 
 	if (pid == 0) {
-		change_userns(_metadata, syncfds);
-		if (__do_binderfs_test(_metadata))
+		change_userns(syncfds);
+		if (__do_binderfs_test())
 			exit(2);
 		exit(EXIT_SUCCESS);
 	}
 
-	change_idmaps(_metadata, syncfds, pid);
+	change_idmaps(syncfds, pid);
 
 	ret = wait_for_pid(pid);
 	if (ret) {

-- 
2.56.1.987.g2ec0ab4260-goog

