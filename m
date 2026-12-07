From: Kamil Rodzik <kamil.rodzik@intive.com>
Subject: [PATCH 0/2] gweb: Fix https requests and a busy loop on failed
 writes
Date: Mon, 07 Dec 2026 15:42:58 +0100
Message-Id: <20261207-gweb-send-watch-and-tls-v1-0-f798f1aca975@intive.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAPLFFmsC/yXMSQrDMAyF4asErSuIDBnoVUoXHpREobjFcgYIu
 XvdZve+xfsPUE7CCvfqgMSrqLxjAd0q8JONI6OEYjC1acnUHY4bO1SOATeb/YS2rPxSpMYHGqi
 1jeuhvD+JB9n/5cfzsi5uZp9/OTjPL5F2NEx7AAAA
X-Change-ID: 20261207-gweb-send-watch-and-tls-15cd1f16a5b8
To: connman@lists.linux.dev
Cc: Grant Erickson <gerickson@nuovations.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796654578; l=2044;
 i=kamil.rodzik@intive.com; s=20261207; h=from:subject:message-id;
 bh=h8VJr4VfATaY3BfwddaHg3r0FyJ+umw/ndtXAAY+xXM=;
 b=v8J13SlLnY1oROBESq78NsFqdDgD/P8ciZrBQ5mKWo1QOTEDW5VQPVScXYTmTgb8gmgGKNvtf
 Zf5It/bnKHaDxN1QkCUbQYGO1UCelr7A59DFq6jFmjeIjRwDuZhmYn6
X-Developer-Key: i=kamil.rodzik@intive.com; a=ed25519;
 pk=o4bFrhquWwCsoR55zwQg1j4VYWHF+kKqaKFitEdzWOU=
X-Endpoint-Received: by B4 Relay for kamil.rodzik@intive.com/20261207 with auth_id=1781
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

We found the busy loop fixed by 1/2 on connman 1.42 on an embedded
device. A captive portal redirected the online check to https, the
portal rejected the TLS 1.0 handshake that giognutls offers, and
connmand went to 100 % CPU and stopped answering D-Bus on every check
of that network.

On master the busy loop is hidden by a second bug, fixed in 2/2: since
35b9bec4248f no https request uses TLS, so no handshake happens and
the request fails right away. The order keeps every commit free of the
busy loop.

To reproduce 1/2 with 2/2 applied but without 1/2:

  openssl req -x509 -newkey rsa:2048 -nodes -keyout key.pem \
          -out cert.pem -days 1 -subj /CN=localhost
  openssl s_server -accept 4433 -cert cert.pem -key key.pem -tls1_2 -www

then request https://localhost:4433/ with gweb from a process whose
main loop keeps running after the result (tools/web-test quits its
loop in the result callback, so it does not show it). The result is
reported as "Handshake failed" and the process then spins at 100 %
CPU. With 1/2 it stays idle. With 2/2 applied, requests to a TLS 1.0
server and to a plain http server behave the same with and without
1/2.

The series applies to master and on top of the pending "wispr:
Complete Every Online Check, So Continuous Mode Never Stalls" series
[1], without conflicts. With that series applied the busy loop is
still there, and 1/2 still stops it.

[1] https://lore.kernel.org/connman/20261112042551.1613107-1-gerickson@nuovations.com/

giognutls still only offers TLS 1.0 and SSL 3.0, so https requests to
current servers keep failing. This series does not change that.

---
Kamil Rodzik (2):
      gweb: Stop the send watch when a write fails
      gweb: Use TLS again for https URLs

 gweb/gweb.c | 17 +++++++++++++----
 1 file changed, 13 insertions(+), 4 deletions(-)
---
base-commit: 9e46e4a021cd8566b942d1a72b41b14a0a58f506
change-id: 20261207-gweb-send-watch-and-tls-15cd1f16a5b8

Best regards,
--  
Kamil Rodzik <kamil.rodzik@intive.com>

