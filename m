From: Bernd Schubert <bernd@bsbernd.com>
Date: Tue, 08 Dec 2026 01:26:39 +0100
Subject: [PATCH 8/9] fuse: {io-uring} End zero-copy requests on buffer
 release
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-fuse-fixes-for-7-5-v1-8-eb4f38af7c76@bsbernd.com>
References: <20261208-fuse-fixes-for-7-5-v1-0-eb4f38af7c76@bsbernd.com>
In-Reply-To: <20261208-fuse-fixes-for-7-5-v1-0-eb4f38af7c76@bsbernd.com>
To: fuse-devel@lists.linux.dev, Miklos Szeredi <miklos@szeredi.hu>, 
 Bernd Schubert <bschubert@ddn.com>, Luis Henriques <luis@igalia.com>, 
 Shuah Khan <shuah@kernel.org>, Christian Brauner <brauner@kernel.org>
Cc: Miklos Szeredi <mszeredi@redhat.com>, 
 Joanne Koong <joannelkoong@gmail.com>, 
 Pavel Begunkov <asml.silence@gmail.com>, linux-kselftest@vger.kernel.org, 
 Bernd Schubert <bernd@bsbernd.com>
X-Mailer: b4 0.17-dev-f0275
X-Developer-Signature: v=1; a=openpgp-sha256; l=6235; i=bernd@bsbernd.com;
 h=from:subject:message-id; bh=xLhJh4D7SV1AxtpD22AJUcMXHZK0uExvh1Z3ca79kCo=;
 b=owGbwMvMwCFm9Dnz3fRepz+Mp9WSGLLF/U4uf617YVI014NZjMH/Dey+/JObu1CY5ebWwi4mn
 +yfvya5dpSyMIhxMMiKKbJ0SeyxnfKPT1bt6/rrMHNYmUCGMHBxCsBERIwZ/ld9Oyqvvp4v+V2V
 X9iKy4vO/ZxWt31TUkupz+n8bzs3vWhm+MO3bXatZLdrjTTn26+vgnlDn+62O7fcnNfmwqKlyvc
 4DzABAA==
X-Developer-Key: i=bernd@bsbernd.com; a=openpgp;
 fpr=8A18BC3D94FE0E1D26F5AFD732F369EE978D42FC
X-Endpoint-Received: by B4 Relay for bernd@bsbernd.com/default with auth_id=772
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Prevent a silent data corruption when the fuse server accesses a
zero-copy buffer after the application's read()/write() call has
returned to the application.

A zero-copy FUSE_READ or FUSE_WRITE registers the application's pages
as a fixed buffer in the fuse server's io_uring. The fuse server fills
them with READ_FIXED from its backing store, or stores them with
WRITE_FIXED. With direct IO the pages are the application's buffer,
else page cache pages.

- connection abort while reads/writes are in flight
- read() returns -ECONNABORTED to the application. The application
  handles the error, but does not abort and puts other data into
  these buffers.
- Fuse abort does not stop the fuse server or its io_uring immediately.
  {READ,WRITE}_FIXED still accesses the registered buffer, either
  overwriting the new data or storing it in the backing store. No
  error is reported.

Solution is to add an io-uring ref counter into struct fuse_req, that
has a reference for the ring-entry and the io-uring buffer.

The selftest zero_copy_release checks that read() does not return
while the fuse server still holds the registered pages.

Signed-off-by: Bernd Schubert <bernd@bsbernd.com>
---
 fs/fuse/dev_uring.c                                | 25 ++++++++++++++--
 fs/fuse/fuse_dev_i.h                               |  6 ++++
 .../selftests/filesystems/fuse/fuse_uring_test.c   | 34 ++++++++++++++++++++++
 3 files changed, 63 insertions(+), 2 deletions(-)

diff --git a/fs/fuse/dev_uring.c b/fs/fuse/dev_uring.c
index 54f9fc92306d..d6d99f9ba303 100644
--- a/fs/fuse/dev_uring.c
+++ b/fs/fuse/dev_uring.c
@@ -36,6 +36,7 @@ struct fuse_uring_pdu {
 };
 
 struct fuse_zero_copy_bvs {
+	struct fuse_req *req;
 	unsigned int nr_bvs;
 	struct bio_vec bvs[];
 };
@@ -166,6 +167,18 @@ static void zero_copy_unregister(struct io_uring_cmd *cmd,
 	}
 }
 
+/*
+ * Drop one hold on the end of the request, the last one ends it.
+ * The server can still reach the request pages through a zero-copy buffer
+ * until io_uring releases it, so the client must not get the request back
+ * before.
+ */
+static void fuse_uring_req_put_end(struct fuse_req *req)
+{
+	if (refcount_dec_and_test(&req->uring_end_cnt))
+		fuse_request_end(req);
+}
+
 static void fuse_uring_req_end(struct fuse_ring_ent *ent, struct fuse_req *req,
 			       int error, unsigned int issue_flags)
 {
@@ -193,7 +206,7 @@ static void fuse_uring_req_end(struct fuse_ring_ent *ent, struct fuse_req *req,
 		req->out.h.error = error;
 
 	clear_bit(FR_SENT, &req->flags);
-	fuse_request_end(req);
+	fuse_uring_req_put_end(req);
 }
 
 /* Abort all list queued request on the given ring queue */
@@ -440,7 +453,7 @@ static void fuse_uring_stop_fuse_req_end(struct fuse_req *req)
 {
 	clear_bit(FR_SENT, &req->flags);
 	req->out.h.error = -ECONNABORTED;
-	fuse_request_end(req);
+	fuse_uring_req_put_end(req);
 }
 
 /*
@@ -840,6 +853,7 @@ static void fuse_zero_copy_release(void *priv)
 	for (i = 0; i < zc_bvs->nr_bvs; i++)
 		folio_put(page_folio(zc_bvs->bvs[i].bv_page));
 
+	fuse_uring_req_put_end(zc_bvs->req);
 	kvfree(zc_bvs);
 }
 
@@ -865,6 +879,7 @@ static int fuse_uring_set_up_zero_copy(struct fuse_ring_ent *ent,
 	if (!zc_bvs)
 		return -ENOMEM;
 
+	zc_bvs->req = req;
 	zc_bvs->nr_bvs = ap->num_folios;
 	bvs = zc_bvs->bvs;
 	for (i = 0; i < ap->num_folios; i++) {
@@ -874,6 +889,11 @@ static int fuse_uring_set_up_zero_copy(struct fuse_ring_ent *ent,
 		folio_get(ap->folios[i]);
 	}
 
+	/*
+	 * Without this ref count the application might re-use the buffer
+	 * while fuse-server/io-uring still access it
+	 */
+	refcount_inc(&req->uring_end_cnt);
 	err = io_buffer_register_bvec(ent->cmd, bvs, ap->num_folios,
 				      fuse_zero_copy_release, zc_bvs,
 				      ddir, ent->zero_copy_index,
@@ -1173,6 +1193,7 @@ static void fuse_uring_add_req_to_ring_ent(struct fuse_ring_ent *ent,
 	list_del_init(&req->list);
 
 	ent->fuse_req = req;
+	refcount_set(&req->uring_end_cnt, 1);
 	ent->state = FRRS_FUSE_REQ;
 	list_move_tail(&ent->list, &queue->ent_w_req_queue);
 }
diff --git a/fs/fuse/fuse_dev_i.h b/fs/fuse/fuse_dev_i.h
index a8eba46a3e51..256e9ea50d90 100644
--- a/fs/fuse/fuse_dev_i.h
+++ b/fs/fuse/fuse_dev_i.h
@@ -81,6 +81,12 @@ struct fuse_req {
 	/** @count: refcount */
 	refcount_t count;
 
+	/**
+	 * @uring_end_cnt: fuse-io-uring holders that must drop it before the
+	 * request ends
+	 */
+	refcount_t uring_end_cnt;
+
 	/** @flags: Request flags, updated with test/set/clear_bit() */
 	unsigned long flags;
 
diff --git a/tools/testing/selftests/filesystems/fuse/fuse_uring_test.c b/tools/testing/selftests/filesystems/fuse/fuse_uring_test.c
index b25ef6b5f19f..2008ec5d5834 100644
--- a/tools/testing/selftests/filesystems/fuse/fuse_uring_test.c
+++ b/tools/testing/selftests/filesystems/fuse/fuse_uring_test.c
@@ -8,6 +8,7 @@
 #include <stdio.h>
 #include <string.h>
 #include <sys/mount.h>
+#include <sys/pidfd.h>
 #include <unistd.h>
 
 #include "kselftest_harness.h"
@@ -105,4 +106,37 @@ TEST_F(fuse_uring, zero_copy_cross_ring)
 	fuse_uring_join_reader(app);
 }
 
+/* The server can write the pages of a zero-copy READ until it releases them */
+TEST_F(fuse_uring, zero_copy_release)
+{
+	struct fuse_uring_server srv;
+	struct fuse_uring_ent *ent;
+	struct pollfd pfd;
+	pid_t app;
+
+	ASSERT_EQ(0, fuse_uring_server_start(&srv, true));
+	app = fuse_uring_start_reader(srv.mnt);
+	ASSERT_LT(0, app);
+
+	ent = fuse_uring_serve_until(&srv, FUSE_READ);
+	ASSERT_NE(NULL, ent);
+	ASSERT_TRUE(ent->header.ring_ent_in_out.flags & FUSE_URING_ENT_ZERO_COPY);
+
+	ASSERT_EQ(0, fuse_uring_abort(&srv));
+
+	/* the pidfd polls readable once the app exits after its read() */
+	pfd.fd = pidfd_open(app, 0);
+	pfd.events = POLLIN;
+	ASSERT_LE(0, pfd.fd);
+	EXPECT_EQ(0, poll(&pfd, 1, 1000)) {
+		TH_LOG("read() returned while the server still had its pages");
+	}
+	close(pfd.fd);
+
+	ASSERT_EQ(0, io_uring_unregister_buffers(&srv.ring));
+	EXPECT_EQ(ECONNABORTED, fuse_uring_join_reader(app));
+
+	fuse_uring_server_stop(&srv);
+}
+
 TEST_HARNESS_MAIN

-- 
2.55.0

