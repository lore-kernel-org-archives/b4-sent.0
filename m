From: Yu Gao <evangao.dev@foxmail.com>
Subject: [PATCH ipsec 0/3] xfrm: iptfs: fix skb ownership and packet
 reordering bugs
Date: Tue, 22 Dec 2026 13:16:29 +0800
Message-Id: <20261222-b4-wave1b-iptfs-v1-0-f0ccb2f9f18c@foxmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yWNwQ7CIBBEf6XZs8SCxUR/xXhYYGvXRCQsVpOm/
 y60xzeZebOAUGYSuHYLZJpZ+B0r6EMHfsL4IMWhMpjenLUxRrlBfXEm7RSnMoqyobcYBmPpdIG
 6SplG/m3GG3AS8nDfY/m4J/nSbK3oUEi5jNFPLdqqxxdKobw/wLr+AQQT0xGfAAAA
X-Change-ID: 20261222-b4-wave1b-iptfs-5d05ad425e39
To: netdev@vger.kernel.org, ipsec@lists.linux.dev, 
 Herbert Xu <herbert@gondor.apana.org.au>, 
 Steffen Klassert <steffen.klassert@secunet.com>
Cc: "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Christian Hopps <chopps@labn.net>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797916590; l=858;
 i=evangao.dev@foxmail.com; s=20261125; h=from:subject:message-id;
 bh=KM7N4gjXhm/TlmI65AcXTSLlhn1nnx7hXt5/voxVdug=;
 b=9kjARZHAOG7FkLOIYMHzADpJFWZfDrJRGbTL/sMAFfqKDFi/aWzCkk4MhoaR4D3KHDL5QdYpF
 Ul8oTdTc0ImBpiGUYEksZTGJ2aPfRdTeF94ui2yPsZb1+rO9MocFYPl
X-Developer-Key: i=evangao.dev@foxmail.com; a=ed25519;
 pk=HtDU+fHDhp/b7yb+opRFNaSEtNxybJRlJ2dM9BnxMwU=
X-Endpoint-Received: by B4 Relay for evangao.dev@foxmail.com/20261125 with auth_id=1956
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series fixes three bugs in net/xfrm/xfrm_iptfs.c:

1. Orphan skb2 instead of skb before aggregating subsequent packets in
   iptfs_output_queued().
2. Use memmove() instead of memcpy() for overlapping shifts in
   __vec_shift().
3. Shift by count + 1 in __reorder_drop() to keep xtfs->w_saved[]
   aligned with xtfs->w_wantseq after partial drop timer expiry.

---
Yu Gao (3):
      xfrm: iptfs: orphan subsequent skbs before aggregation
      xfrm: iptfs: use memmove() for overlapping shift in __vec_shift()
      xfrm: iptfs: fix off-by-one window shift in __reorder_drop()

 net/xfrm/xfrm_iptfs.c | 13 ++++++-------
 1 file changed, 6 insertions(+), 7 deletions(-)
---
base-commit: 481815c2a56c0dd952f4ad3a0a02f6cc3b5f1232
change-id: 20261222-b4-wave1b-iptfs-5d05ad425e39

Best regards,
--  
Yu Gao <evangao.dev@foxmail.com>

