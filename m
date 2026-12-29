From: James Sawyer <james@jamessawyer.co.uk>
Subject: [PATCH net v2 0/2] ppp: fix two multilink reassembly bugs
Date: Tue, 29 Dec 2026 14:43:00 +0000
Message-Id: <20261229-ppp-mp-v2-0-1c8347fdf5d7@jamessawyer.co.uk>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/12NQQ6CMBBFr0JmbQkdCgIr72FYlDpIMUDTAZQQ7
 i7gzuX7eXl/BSZviaEIVvA0W7ZDvwNeAjCN7p8k7GNnwAhTiaiEc050TqS1qdIsxiRSOeyy81T
 bzxm6Q08jlL+Rp6olMx6JQ2ssj4NfzrtZnvJ/eZZCiuyKiapUkseob63uiFm/F/KhGcLpBeW2b
 V+kieYSuwAAAA==
X-Change-ID: 20261224-ppp-mp-6fcb68325049
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Paul Mackerras <paulus@ozlabs.org>
Cc: Qingfang Deng <qingfang.deng@linux.dev>, linux-ppp@vger.kernel.org, 
 netdev@vger.kernel.org, stable@vger.kernel.org, 
 James Sawyer <james@jamessawyer.co.uk>, Sashiko <sashiko-bot@kernel.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798555385; l=1359;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=0CGmadmwVfsa/OP/yVLHDAvJYeH0mqxS+qZbLMM3GgM=;
 b=eovDdiglX823Tz1420L2Or6CrzrldPuznzf+m0ioHG76i3/RagjnmmsmvSn55+B9Qrzrz9T0Q
 VLdsisesn5KAifSTuXRbauCsMh+u79G24v8JaTCPHe5V8xyihJ13mr1
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Patch 1 fixes a kernel panic when a multilink fragment arrives in an outer
packet that was reassembled by IP defragmentation. Patch 2 fixes a
use-after-free that Sashiko found while reviewing v1.

Tested on v7.4 with KASAN, using network namespaces in one VM. Fragment
list support was turned off on the outgoing veth device, because veth has
it and physical NICs generally do not. PPTP and L2TPv3 use the same
receive path but were not tested.

The PPP peer can trigger both bugs. The reproducers are available to
maintainers on request.

---
Changes in v2:
- Patch 1: move the check after the test for old sequence numbers, and
  skip frames that hold a complete packet (Sashiko).
- Patch 1: unclone or linearize, not both, and unclone only first
  fragments (Sashiko).
- Patch 2: new, for a use-after-free that was there before (Sashiko).
- Link to v1: https://patch.msgid.link/20261224-ppp-mp-v1-1-87254b45932a@jamessawyer.co.uk

---
James Sawyer (2):
      ppp: do not overwrite the frag_list of multilink fragments
      ppp: fix use-after-free of the multilink queue head

 drivers/net/ppp/ppp_generic.c | 16 ++++++++++++++++
 1 file changed, 16 insertions(+)
---
base-commit: 4fce10a18a46651e1994b112e8fb44038d1c02b3
change-id: 20261224-ppp-mp-6fcb68325049

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

