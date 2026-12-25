From: Bin Luo <luob87709@gmail.com>
Subject: [PATCH] scsi: target: iscsi: Read sk_user_data and orig_data_ready
 under sk_callback_lock
Date: Fri, 25 Dec 2026 12:51:14 +0800
To: "Martin K. Petersen" <mkp@kernel.org>
Cc: Mike Christie <michael.christie@oracle.com>, 
 Dmitry Bogdanov <d.bogdanov@yadro.com>, target-devel@vger.kernel.org, 
 linux-scsi@vger.kernel.org, stable@vger.kernel.org
Message-Id: <20261225045114.375-1-luob87709@gmail.com>
X-Mailer: b4 0.16.0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798174274; l=2621;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=tUEq5kyIDURXg7FWGan8WE8fNPuXO1ExV3P62GM0vfE=;
 b=WBOW/SF6QsubXW3FaWh0KjlPumymKHGvSUZ1nwmbE5MAU8vQ8p8H8wpeVS7P0I9BWChMCh1GI
 PacIyxmKL27BrulWhqrvvGXidvawz2i93rcqSXZtdpXq2R/7RSil0dM
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

iscsi_target_sk_data_ready() has two lock-ordering bugs against concurrent
socket callback setup and teardown:

First, it reads conn = sk->sk_user_data before acquiring sk_callback_lock,
then checks sk->sk_user_data instead of conn under the lock. If
iscsi_target_set_sock_callbacks() installs sk->sk_user_data concurrently,
conn can remain NULL and be dereferenced when testing conn->login_flags.

Second, when LOGIN_FLAGS_READ_ACTIVE is already set, it releases
sk_callback_lock before reading and invoking conn->orig_data_ready. Once
the lock is dropped, iscsi_target_do_login_rx() on its error path can
restore the socket callbacks, clear sk->sk_user_data, and free conn,
leaving iscsi_target_sk_data_ready() to dereference a freed iscsit_conn.

Match iscsi_target_sk_state_change() by reading sk->sk_user_data and
caching conn->orig_data_ready while holding sk_callback_lock, then calling
the cached callback after releasing the lock.

Fixes: d381a8010a05 ("iscsi-target: Add login negotiation multi-plexing support")
Fixes: 1c130ae00b76 ("iscsi-target: make sure to wake up sleeping login worker")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/target/iscsi/iscsi_target_nego.c | 12 ++++++++----
 1 file changed, 8 insertions(+), 4 deletions(-)

--- a/drivers/target/iscsi/iscsi_target_nego.c
+++ b/drivers/target/iscsi/iscsi_target_nego.c
@@ -382,17 +382,21 @@
 
 static void iscsi_target_sk_data_ready(struct sock *sk)
 {
-	struct iscsit_conn *conn = sk->sk_user_data;
+	struct iscsit_conn *conn;
+	void (*orig_data_ready)(struct sock *sk);
 	bool rc;
 
 	trace_sk_data_ready(sk);
-	pr_debug("Entering iscsi_target_sk_data_ready: conn: %p\n", conn);
 
 	write_lock_bh(&sk->sk_callback_lock);
-	if (!sk->sk_user_data) {
+	conn = sk->sk_user_data;
+	if (!conn) {
 		write_unlock_bh(&sk->sk_callback_lock);
 		return;
 	}
+	pr_debug("Entering iscsi_target_sk_data_ready: conn: %p\n", conn);
+	orig_data_ready = conn->orig_data_ready;
+
 	if (!test_bit(LOGIN_FLAGS_READY, &conn->login_flags)) {
 		write_unlock_bh(&sk->sk_callback_lock);
 		pr_debug("Got LOGIN_FLAGS_READY=0, conn: %p >>>>\n", conn);
@@ -406,9 +410,9 @@
 	if (test_and_set_bit(LOGIN_FLAGS_READ_ACTIVE, &conn->login_flags)) {
 		write_unlock_bh(&sk->sk_callback_lock);
 		pr_debug("Got LOGIN_FLAGS_READ_ACTIVE=1, conn: %p >>>>\n", conn);
-		if (iscsi_target_sk_data_ready == conn->orig_data_ready)
+		if (iscsi_target_sk_data_ready == orig_data_ready)
 			return;
-		conn->orig_data_ready(sk);
+		orig_data_ready(sk);
 		return;
 	}
 
-- 
2.43.0

