From: Kamil Rodzik <kamil.rodzik@intive.com>
Date: Mon, 07 Dec 2026 15:42:59 +0100
Subject: [PATCH 1/2] gweb: Stop the send watch when a write fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-gweb-send-watch-and-tls-v1-1-f798f1aca975@intive.com>
References: <20261207-gweb-send-watch-and-tls-v1-0-f798f1aca975@intive.com>
In-Reply-To: <20261207-gweb-send-watch-and-tls-v1-0-f798f1aca975@intive.com>
To: connman@lists.linux.dev
Cc: Grant Erickson <gerickson@nuovations.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796654578; l=2103;
 i=kamil.rodzik@intive.com; s=20261207; h=from:subject:message-id;
 bh=+vitBP0aYmhfnNnb/F2UGjCUs6tvzlk4E3gmzcRHic0=;
 b=Svc5DLMd+nmUigfXj6JBtGwgd3V0Mprkg/KHhvDeqFIQS+ndjuvQJgTaBjoR+CNDXtq7Zge2y
 AIwAq/xn+t0DURoT10E8q2d3IyKn69H3zhiVp7hNbjOXg6EGJGUvZnp
X-Developer-Key: i=kamil.rodzik@intive.com; a=ed25519;
 pk=o4bFrhquWwCsoR55zwQg1j4VYWHF+kKqaKFitEdzWOU=
X-Endpoint-Received: by B4 Relay for kamil.rodzik@intive.com/20261207 with auth_id=1781
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a write to the transport fails, for example because the TLS
handshake was rejected, process_send_buffer() leaves the request in
the send buffer and send_data() keeps its G_IO_OUT watch. The socket
stays writable, so the watch fires again at once and the process
spins at 100 % CPU. The read side reports the failure to the result
callback, but the send watch stays until the session is closed.

The spin runs at default priority and starves lower priority sources,
such as the idle source gdbus uses to dispatch incoming D-Bus
messages, so connmand stops answering D-Bus while it spins.

Remember a failed write and remove the send watch. The failure is
still reported by the read side as before.
---
 gweb/gweb.c | 12 ++++++++++--
 1 file changed, 10 insertions(+), 2 deletions(-)

diff --git a/gweb/gweb.c b/gweb/gweb.c
index 0a87da64..b63f6a67 100644
--- a/gweb/gweb.c
+++ b/gweb/gweb.c
@@ -125,6 +125,7 @@ struct web_session {
 	bool body_done;
 	bool more_data;
 	bool request_started;
+	bool send_failed;
 
 	enum chunk_state chunck_state;
 	gsize chunk_size;
@@ -847,8 +848,10 @@ static bool process_send_buffer(struct web_session *session)
 	debug(session->web, "status %u bytes to write %zu bytes written %zu",
 					status, count, bytes_written);
 
-	if (status != G_IO_STATUS_NORMAL && status != G_IO_STATUS_AGAIN)
+	if (status != G_IO_STATUS_NORMAL && status != G_IO_STATUS_AGAIN) {
+		session->send_failed = true;
 		return false;
+	}
 
 	g_string_erase(buf, 0, bytes_written);
 
@@ -999,6 +1002,11 @@ static gboolean send_data(GIOChannel *channel, GIOCondition cond,
 	if (process_send_buffer(session))
 		return TRUE;
 
+	if (session->send_failed) {
+		session->send_watch = 0;
+		return FALSE;
+	}
+
 	if (process_send_file(session))
 		return TRUE;
 
@@ -1010,7 +1018,7 @@ static gboolean send_data(GIOChannel *channel, GIOCondition cond,
 
 	process_send_buffer(session);
 
-	if (session->body_done) {
+	if (session->body_done || session->send_failed) {
 		session->send_watch = 0;
 		return FALSE;
 	}

-- 
2.34.1

