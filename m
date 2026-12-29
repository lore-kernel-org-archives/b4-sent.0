From: Maksim Kukuruza <cyeteam@proton.me>
Subject: [PATCH net v2 0/2] net: wwan: t7xx: Fix TX release and raw IP RX
 headers
Date: Tue, 29 Dec 2026 12:54:13 +0400
Message-Id: <20261229-b4-t7xx-fm350-s1-v2-0-ec45ade0692a@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNwQ6CMBBEf4Xs2TV0wRY4+R+Gg8Wt1ISWtJVgC
 P8u4NnjTN68WSBysByhyRYIPNlovdsCnTLo+rt7MtrHloFykoIEoS4xqXlGMxSXHKNAU1EtK60
 q1RFsszGwsfOhvIHjBO2vjG/94i7tsh3rbUw+fI7jSRzw/49JYI6qKIwpJclayesYfPLuPDC06
 7p+ASGpFYfHAAAA
X-Change-ID: 20261212-b4-t7xx-fm350-s1-f82968b787c2
To: Chandrashekar Devegowda <chandrashekar.devegowda@intel.com>, 
 Liu Haijun <haijun.liu@mediatek.com>, 
 Ricardo Martinez <ricardo.martinez@linux.intel.com>, 
 Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Sergey Ryazanov <ryazanov.s.a@gmail.com>, 
 Johannes Berg <johannes@sipsolutions.net>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: netdev@vger.kernel.org, Willem de Bruijn <willemb@google.com>, 
 Ilpo Jarvinen <ilpo.jarvinen@linux.intel.com>, 
 Maksim Kukuruza <cyeteam@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798534453; l=2259;
 i=cyeteam@proton.me; s=proton; h=from:subject:message-id;
 bh=XEgAjoRw0B3DP7+VsGQiMvt5+DzJxQmRE6TvOAiIP7o=;
 b=x2wr78QhE/wXCRtlPEcv+Zb/gtoBb86GtdOU0m85VGe4agqCiDY5TE2E2YhJieFxIukm6yDuF
 rakBz96l3WoCDsYmz6Pv9kXQC1Y11k7HhhBroFljpLYHq0viLN8bEI+
X-Developer-Key: i=cyeteam@proton.me; a=ed25519;
 pk=uUJG+WREb5BxI+5gcvuWh+gdI+boUQNjJ4NhBkL1ptI=
X-Endpoint-Received: by B4 Relay for cyeteam@proton.me/proton with auth_id=1847
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This v2 replaces the nine-patch v1 series with two small, independent fixes
for the MediaTek T700 data path: skip TX buffer release when hardware hasn't
completed any descriptor, and set the MAC header before handing a raw IP
packet to GRO.

Both bugs showed up on my Fibocom FM350-GL, which had TX stalls and an RX
panic on an out-of-tree driver carrying a larger set of fixes. I haven't
booted this exact two-patch series on hardware. Instead, I tested the pair,
each patch on its own, and the unpatched baseline in x86-64 QEMU with
instrumented KUnit builds on 38541e187605. The TX test used fixed ring
indices without DMA, and the RX test checked IPv4 and IPv6 skbs at the GRO
call. The net_core KUnit suite passed in all four builds. After rebasing
onto net/main (a786e9f71866), I also built t7xx with GCC and Clang at W=1.

Claude helped track down both bugs and wrote the original patches. Codex
reviewed the series, changed the TX expression to preserve zero-budget
callers, ran the local checks, and drafted the v2 commit messages.

Changes in v2:
- Rebase onto current net/main (a786e9f71866) as Willem de Bruijn requested.
- Trim the series to v1 1/9 and 8/9 as 1/2 and 2/2, replacing all of v1.
- Use a conditional minimum in TX release so a zero budget still means no
  limit. Leave the RX diff unchanged and update the test notes in both
  patches.
- Drop Cc: stable@vger.kernel.org.
- Hold v1 3/9 and 4/9 for a separate polling series.
- Drop v1 2/9, 5/9, 6/9, 7/9, and 9/9 while reworking credit accounting,
  suspend handling, queue wakeups, and empty fragments after Sashiko's
  review.
- Link to v1: https://lore.kernel.org/netdev/20261212-b4-t7xx-fm350-s1-v1-0-733ff4626976@proton.me/

Signed-off-by: Maksim Kukuruza <cyeteam@proton.me>
---
Maksim Kukuruza (2):
      net: wwan: t7xx: Skip TX release when no DRB is done
      net: wwan: t7xx: Set the MAC header of RX packets

 drivers/net/wwan/t7xx/t7xx_hif_dpmaif_tx.c | 2 +-
 drivers/net/wwan/t7xx/t7xx_netdev.c        | 1 +
 2 files changed, 2 insertions(+), 1 deletion(-)
---
base-commit: a786e9f71866ac875e994e166e555e1da57042c4
change-id: 20261212-b4-t7xx-fm350-s1-f82968b787c2

Best regards,
--  
Maksim Kukuruza <cyeteam@proton.me>

