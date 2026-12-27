From: Bin Luo <luob87709@gmail.com>
Date: Sun, 27 Dec 2026 17:55:26 +0800
Subject: [PATCH] scsi: iscsi_tcp: queue xmit under sk_callback_lock in
 iscsi_sw_tcp_write_space()
To: Lee Duncan <lduncan@suse.com>, Chris Leech <cleech@redhat.com>, 
 Mike Christie <michael.christie@oracle.com>, 
 "James E.J. Bottomley" <James.Bottomley@HansenPartnership.com>, 
 "Martin K. Petersen" <mkp@kernel.org>
Cc: open-iscsi@googlegroups.com, linux-scsi@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org
Message-ID: <179836559395.358.4098647682471268884.iscsi-tcp-write-space-uaf-v1@b4>
X-Mailer: b4 0.16.0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798365593; l=1807;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=B98UQQOOAPcTTuXe5dpIPQWHziKKVYCw8ILd7gwG7fw=;
 b=63kAP7Rf50Sghwv+Ywb7Pn0eBRDXi6DR0S8JhewEMixacUMRgVA4MSirgcP/JqJjMFKuy3GG7
 +S8nW4Jmt3OCFr49HZXmtvHa8TiSwjeeIcivlXDh20ZRaU6I1WETsVh
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

iscsi_sw_tcp_write_space() drops sk_callback_lock before calling
old_write_space(), and then dereferences conn in ISCSI_SW_TCP_DBG()
and iscsi_conn_queue_xmit() without holding sk_callback_lock or a
reference on conn.

Because iscsi_sw_tcp_release_conn() relies on
iscsi_sw_tcp_conn_restore_callbacks() taking
write_lock_bh(&sk->sk_callback_lock) to synchronize against socket
callbacks before iscsi_conn_teardown() flushes conn->xmitwork and
frees conn, a concurrent teardown (for example when
setsockopt(SO_SNDBUF) invokes sk_write_space() after
kernel_sock_shutdown() has released lock_sock()) can free conn while
iscsi_sw_tcp_write_space() still accesses it and re-queues
conn->xmitwork.

Move ISCSI_SW_TCP_DBG() and iscsi_conn_queue_xmit() under
sk_callback_lock, matching iscsi_sw_tcp_data_ready() and
iscsi_sw_tcp_state_change(), and call old_write_space() after
unlocking.

Fixes: 03adb5f91280 ("[SCSI] iscsi_tcp: fix locking around iscsi sk user data")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/scsi/iscsi_tcp.c | 6 +++---
 1 file changed, 3 insertions(+), 3 deletions(-)

diff --git a/drivers/scsi/iscsi_tcp.c b/drivers/scsi/iscsi_tcp.c
index 9260b1c..27f5a45 100644
--- a/drivers/scsi/iscsi_tcp.c
+++ b/drivers/scsi/iscsi_tcp.c
@@ -234,12 +234,12 @@ static void iscsi_sw_tcp_write_space(struct sock *sk)
 	tcp_conn = conn->dd_data;
 	tcp_sw_conn = tcp_conn->dd_data;
 	old_write_space = tcp_sw_conn->old_write_space;
-	read_unlock_bh(&sk->sk_callback_lock);
-
-	old_write_space(sk);
 
 	ISCSI_SW_TCP_DBG(conn, "iscsi_write_space\n");
 	iscsi_conn_queue_xmit(conn);
+	read_unlock_bh(&sk->sk_callback_lock);
+
+	old_write_space(sk);
 }
 
 static void iscsi_sw_tcp_conn_set_callbacks(struct iscsi_conn *conn)

