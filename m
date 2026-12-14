From: Tobias Wiesing <tobias@hueske.digital>
Subject: [PATCH net 0/2] tcp: TSecr of ACKs sent by a request socket
Date: Mon, 14 Dec 2026 19:45:13 +0100
Message-Id: <20261214-tsecr-reqsk-ack-v1-0-de83533e284d@hueske.digital>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIADk5IGsC/yWMwQrCQAwFf6XkbKAbtaC/Ih5qfNVYWDXZilD67
 656nIGZmQJuCNo3MzleFnbPFdKqIb32+QK2c2WSVrokacMloM6OZ4zc68itDCrrpFvtdlSrh2O
 w9+94oIxCx7+M6XSDlu+LluUDaJNWRHgAAAA=
X-Change-ID: 20261214-tsecr-reqsk-ack-02fc231c5c69
To: Eric Dumazet <edumazet@kernel.org>, 
 Neal Cardwell <ncardwell@google.com>, Kuniyuki Iwashima <kuniyu@google.com>, 
 "David S. Miller" <davem@davemloft.net>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Willem de Bruijn <willemb@google.com>, 
 Simon Horman <horms@kernel.org>, Shuah Khan <shuah@kernel.org>
Cc: netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, stable@vger.kernel.org, 
 Tobias Wiesing <tobias@hueske.digital>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797273916; l=1155;
 i=tobias@hueske.digital; s=20261214; h=from:subject:message-id;
 bh=kxCLGfjC7QtPWz3nlbcBswZaAB4caE1Y15AjWLdNL8M=;
 b=BdvEAr++FUd9kt82X+SjvFB/0ccM0VAfUy2OyoNZSzHytmYGg8YTHhlFtEohHiAZeIVPbXLbx
 gShrx83v2h5CVA9bFFCcr16A28jGXtKD3cIbz8FblviL8FBOw1JjgNQ
X-Developer-Key: i=tobias@hueske.digital; a=ed25519;
 pk=lB2Y4ypQoRXtPVaWuTqeApFTGBeNRUtOBOkAd6ysrGE=
X-Endpoint-Received: by B4 Relay for tobias@hueske.digital/20261214 with auth_id=1877
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A request socket answers an out-of-window segment, a keepalive probe
for example, with an ACK whose TSval tcp_check_req() does not know, and
drops the peer's echo of it since 3ba075278c11. With TCP_DEFER_ACCEPT,
Apache's default on Linux, the request then waits for the end of the
defer period, 31 s or more, whenever a keepalive probe reaches the idle
connection first.

Patch 1 records that TSval, patch 2 adds a packetdrill test that fails
without it (ipv4, ipv4-mapped-ipv6, ipv6) and passes with it, run in
virtme-ng on 7.4-rc7.

---
Tobias Wiesing (2):
      tcp: record the TSval of ACKs sent by a request socket
      selftests/net: packetdrill: add a TSecr test for ACKs of a request socket

 net/ipv4/tcp_ipv4.c                                |  9 ++++++-
 net/ipv6/tcp_ipv6.c                                |  9 ++++++-
 .../net/packetdrill/tcp_ts_tsecr_reqsk_ack.pkt     | 30 ++++++++++++++++++++++
 3 files changed, 46 insertions(+), 2 deletions(-)
---
base-commit: 548a0565220f0d095aa203f03f0c84dd33f5cebc
change-id: 20261214-tsecr-reqsk-ack-02fc231c5c69

Best regards,
--  
Tobias Wiesing <tobias@hueske.digital>

