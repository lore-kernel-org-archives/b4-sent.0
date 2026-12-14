From: Tobias Wiesing <tobias@hueske.digital>
Date: Mon, 14 Dec 2026 19:45:15 +0100
Subject: [PATCH net 2/2] selftests/net: packetdrill: add a TSecr test for
 ACKs of a request socket
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-tsecr-reqsk-ack-v1-2-de83533e284d@hueske.digital>
References: <20261214-tsecr-reqsk-ack-v1-0-de83533e284d@hueske.digital>
In-Reply-To: <20261214-tsecr-reqsk-ack-v1-0-de83533e284d@hueske.digital>
To: Eric Dumazet <edumazet@kernel.org>, 
 Neal Cardwell <ncardwell@google.com>, Kuniyuki Iwashima <kuniyu@google.com>, 
 "David S. Miller" <davem@davemloft.net>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Willem de Bruijn <willemb@google.com>, 
 Simon Horman <horms@kernel.org>, Shuah Khan <shuah@kernel.org>
Cc: netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, Tobias Wiesing <tobias@hueske.digital>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797273916; l=2015;
 i=tobias@hueske.digital; s=20261214; h=from:subject:message-id;
 bh=G4+oik5+1Chbcp9op0R+elRWKp0RwdMwg9maJLRqHdw=;
 b=zsiOd5bpUI2RF3JAZVixW/15WaKaNLP1+MD3cxstX8U/o4Iuin4mKGjaKgHkH+w+BBIU2pzLp
 VTV5hovgwovCHO6EDv81EiSE6JSekNkuFSIQv4TKFKd3DKy0Q7CFZXe
X-Developer-Key: i=tobias@hueske.digital; a=ed25519;
 pk=lB2Y4ypQoRXtPVaWuTqeApFTGBeNRUtOBOkAd6ysrGE=
X-Endpoint-Received: by B4 Relay for tobias@hueske.digital/20261214 with auth_id=1877
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A request socket held in SYN_RECV by TCP_DEFER_ACCEPT answers a
keepalive probe with an ACK that carries a new TSval. Data that echoes
it must complete the connection.

Without the previous patch the data is dropped and accept() returns
EAGAIN, for ipv4, ipv4-mapped-ipv6 and ipv6.

Signed-off-by: Tobias Wiesing <tobias@hueske.digital>
---
 .../net/packetdrill/tcp_ts_tsecr_reqsk_ack.pkt     | 30 ++++++++++++++++++++++
 1 file changed, 30 insertions(+)

diff --git a/tools/testing/selftests/net/packetdrill/tcp_ts_tsecr_reqsk_ack.pkt b/tools/testing/selftests/net/packetdrill/tcp_ts_tsecr_reqsk_ack.pkt
new file mode 100644
index 00000000000..0910fdf367d
--- /dev/null
+++ b/tools/testing/selftests/net/packetdrill/tcp_ts_tsecr_reqsk_ack.pkt
@@ -0,0 +1,30 @@
+// SPDX-License-Identifier: GPL-2.0
+//
+// A request socket answers an out-of-window segment, such as a keepalive
+// probe, with an ACK that carries a new TSval. A segment that echoes it
+// must pass the TSecr check of the request socket.
+
+`./defaults.sh`
+
+    0 socket(..., SOCK_STREAM|SOCK_NONBLOCK, IPPROTO_TCP) = 3
+   +0 setsockopt(3, SOL_SOCKET, SO_REUSEADDR, [1], 4) = 0
+   +0 setsockopt(3, SOL_TCP, TCP_DEFER_ACCEPT, [5], 4) = 0
+   +0 bind(3, ..., ...) = 0
+   +0 listen(3, 1) = 0
+
+   +0 < S 0:0(0) win 20000 <mss 1000,sackOK,TS val 100 ecr 0>
+   +0 > S. 0:0(0) ack 1 <mss 1460,sackOK,TS val 100 ecr 100>
+
+// TCP_DEFER_ACCEPT drops the bare ACK: the request stays in SYN_RECV.
+  +.1 < . 1:1(0) ack 1 win 20000 <nop,nop,TS val 200 ecr 100>
+
+// A keepalive probe, one byte below the window, gets an ACK with a newer TSval.
+  +.1 < . 0:0(0) ack 1 win 20000 <nop,nop,TS val 300 ecr 100>
+   +0 > . 1:1(0) ack 1 <nop,nop,TS val 300 ecr 100>
+
+// Data that echoes that TSval completes the connection.
+  +.1 < P. 1:11(10) ack 1 win 20000 <nop,nop,TS val 400 ecr 300>
+   +0 accept(3, ..., ...) = 4
+   +0 read(4, ..., 10) = 10
+   +0 close(4) = 0
+   +0 close(3) = 0

-- 
Git-157)

