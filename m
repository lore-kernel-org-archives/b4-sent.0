From: James Sawyer <james@jamessawyer.co.uk>
Subject: [PATCH net v2 0/3] gre: fix GRO and GSO of packets with a checksum
Date: Tue, 29 Dec 2026 14:43:52 +0000
Message-Id: <20261229-gre-gro-csum-v2-0-5ce71096ac65@jamessawyer.co.uk>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/22NwQ6CMBiDX4X8Z0fcIoqefA/DYYwOhoGZ/YASw
 rs78Oqhhzbt14UYwYHpliwUMDl2vo9GHRIyje5rCFdFT+qozlKpk6gDorwwPHbCWptBAhqoKE5
 eAdZ9dtyDegxU/EIeyxZm2EBbrXE8+DDvp5Pcy//5kxRSZCZX14vKK23Le6s7MOv3jJAan45PK
 tZ1/QLyppddxwAAAA==
X-Change-ID: 20261224-gre-gro-csum-fff5e1eeaeed
To: "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Willem de Bruijn <willemb@google.com>, 
 Simon Horman <horms@kernel.org>, 
 Alice Mikityanska <alice.kernel@fastmail.im>
Cc: Alexander Duyck <alexanderduyck@fb.com>, 
 Brad Fitzpatrick <bradfitz@tailscale.com>, netdev@vger.kernel.org, 
 stable@vger.kernel.org, Sashiko <sashiko-bot@kernel.org>, 
 James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798555435; l=1590;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=BSFkJ7417MK538Q9co9KYF2jOpRzCILr/YFvHKfOyAQ=;
 b=qQ1XDdEHWZetADt35X/DKso4rG+0B+A5B8NZZQH/h9Qc8OX+vE/EPrrCdrHNBknvBKxoJsjyB
 aG1v6jGdKvPDljFfCUCKduPOwez0rU66rdNqSCJyblI+m0mYGOF4puP
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Patch 2 is v1 of this series. Sashiko pointed out that it breaks forwarded
UDP on NICs with NETIF_F_GSO_GRE_CSUM in gso_partial_features, such as ice
and mlx5. The cause is in gre_gso_segment(), and patch 1 fixes it first.
Patch 3 fixes a separate bug in the GRO flow check.

Note for stable: patch 2 needs patch 1 on kernels that have commit
5f17ae0f595a ("udp: gso: Fix handling checksum in __udp_gso_segment").
With rx-gro-list it also needs commit ab5b219a7340 ("net: gso: fall back
to skb_segment when fraglist cannot satisfy checksum"), for which I found
backports to 6.1 and later only.

Tested in VMs on v7.4. Partial GSO was tested with a dummy device that
advertises the features of ice, not on real hardware, and I did not check
the inner UDP checksum that such hardware produces.

---
Changes in v2:
- Patch 1: new, so that patch 2 does not break partially segmented UDP
  (Sashiko).
- Patch 2: no code change; limit the stable tag to 6.1 and later.
- Patch 3: new (Sashiko).
- Link to v1: https://patch.msgid.link/20261224-gre-gro-csum-v1-1-5c829728dafb@jamessawyer.co.uk

---
James Sawyer (3):
      gre: fix the checksum of partially segmented UDP packets
      gre: set SKB_GSO_GRE_CSUM when completing GRO
      gre: compare the key, not the checksum, in gre_gro_receive()

 net/ipv4/gre_offload.c | 18 +++++++++++++++---
 1 file changed, 15 insertions(+), 3 deletions(-)
---
base-commit: 4fce10a18a46651e1994b112e8fb44038d1c02b3
change-id: 20261224-gre-gro-csum-fff5e1eeaeed

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

