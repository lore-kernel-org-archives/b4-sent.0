From: James Sawyer <james@jamessawyer.co.uk>
Subject: [PATCH net-next v2 0/2] ipv6: do not confirm the neighbour on
 ICMPv6 PMTU updates
Date: Mon, 14 Dec 2026 11:09:55 +0000
Message-Id: <20261214-ipv6-pmtu-no-neigh-confirm-v2-0-fff8fa689613@jamessawyer.co.uk>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42OQQ6CMBREr2L+2k9ogwVdeQ/DAsoHPoaWtAUhh
 LsLeAGXk5l5Myt4ckweHpcVHE3s2ZpdyOsFdFuYhpCrXYOMpRJSSORhUjj0YURj0RA3LWpranY
 9ZiopqluiyzSVsAMGRzXPJ/wFhsIenwPkP8ePZUc6HOwj27IP1i3nj0mcjX8mJ4EC4zrOYiUzV
 ab3Z1f05H3xWchF2kbjG/Jt274VMUMA6AAAAA==
X-Change-ID: 20261212-ipv6-pmtu-no-neigh-confirm-864ad54cb772
To: David Ahern <dsahern@kernel.org>, Ido Schimmel <idosch@nvidia.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Xin Long <lucien.xin@gmail.com>
Cc: netdev@vger.kernel.org, quic@lists.linux.dev, 
 James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797246597; l=1023;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=QIAHsZ39z2n0MLWXRR2616szA/setWbEpiyWMQNysi4=;
 b=ji3+pOLK1v7asNj65bsUOwO3cSg1+TTE1HJ89fG/SWl4J5QU7z93EWaJiXW/+ZLjJL/09FMKo
 3iqS7LZMFdjAbYtothyVXNNYMjsst8K3UPT1Oy33eEsfgNT2k2tpRQX
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This applies on its own and on top of Vladimir Vdovin's "ipv6: Cache
pmtu for all paths of a multipath route" v6, which changes the
exception handling in __ip6_rt_update_pmtu() but not the neighbour
confirm.

---
Changes in v2:
- Add 2/2: QUIC's ICMP PMTU handler confirms the neighbour the same
  way (Sashiko). Not reachable in net-next until QUIC sockets can be
  connected; tested with Xin Long's posted socket series applied.
- 1/2 is unchanged.
- Link to v1: https://patch.msgid.link/20261212-ipv6-pmtu-no-neigh-confirm-v1-1-0f0806286b79@jamessawyer.co.uk

---
James Sawyer (2):
      ipv6: do not confirm the neighbour on ICMPv6 PMTU updates
      quic: do not confirm the neighbour on ICMP PMTU updates

 net/ipv6/route.c  | 6 +++++-
 net/quic/packet.c | 2 +-
 2 files changed, 6 insertions(+), 2 deletions(-)
---
base-commit: 82560a7ce5dd73a01856b11124e81fd868e7bf54
change-id: 20261212-ipv6-pmtu-no-neigh-confirm-864ad54cb772

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

