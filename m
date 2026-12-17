From: Christopher Griffin <christophergriffin05@gmail.com>
Subject: [PATCH RFC ath-next v2 0/3] wifi: ath12k: the DT
 ieee80211-freq-limit property, per device
Date: Thu, 17 Dec 2026 11:47:33 -0600
Message-Id: <20261217-b4-ath12k-of-freq-limit-v2-0-8aedc1cd6c90@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIADUgJGsC/3WOzQ6CMBCEX4Xs2TVtEYKeTEx8AK+GA/QHVvnRt
 hIM4d0tcPY4u/PNzAROW9IOTtEEVg/kqO+CELsIZF10lUZSQYNgIuWCZVgesPA1F0/sDRqr39h
 QSx6lYolKOI9TpSDQL6sNjWvyHW7Xy3ILIHZ69JBvBvcpH1r6JX951+R8b7/rloGv4FbL2d/ag
 SNDGYbFR1PKzCTnqi2o2cu+hXye5x/DVUPt4QAAAA==
X-Change-ID: 20261208-b4-ath12k-of-freq-limit-cd05d51136dd
To: Jeff Johnson <jjohnson@kernel.org>
Cc: Johannes Berg <johannes@sipsolutions.net>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Baochen Qiang <baochen.qiang@oss.qualcomm.com>, 
 Vasanthakumar Thiagarajan <vasanthakumar.thiagarajan@oss.qualcomm.com>, 
 linux-wireless@vger.kernel.org, ath12k@lists.infradead.org, 
 devicetree@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797529653; l=5728;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=3dRU2jdma6tmuSvitIVihjaoWirCLD6SLZ3V0s3eB2I=;
 b=RgBASk+KdkMiLfOFOJbz46/Cc7WAiGb7m9W2cpyW7kmuQiFWrIHp6x+zH8ve5gkbMouqwwDEM
 uv9oz1PMKVcCOZA5SmMhURU5NKG7/Rl1d+eGw50a+AbYZCwXX2ZEGjk
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ath9k, ath10k, ath11k and mt76 let the DT node of a device limit it to
the frequencies its front end serves. ath12k has no such thing, and I
need it for an IPQ5332 access point with two QCN9274 hw2.0 cards: the
2.4 GHz card runs as a single MAC, its board data announces 2.4, 5 and
6 GHz, and a scan that includes 5 GHz channels on it makes the
firmware (WLAN.WBE.1.6-01243) assert on about every second run.

This is an RFC because the simple form, the call of
wiphy_read_of_freq_limits() that ath11k has, does not fit ath12k: that
function reads the node of the wiphy's device and limits every band of
the wiphy, and an ath12k wiphy can hold the radios of several devices,
each with a node of its own. The series reads the property per device
and applies it to the bands and the frequency range of that device's
radios only.

Patch 1 lets the four ath12k bindings carry the property. Patch 2
reads it and applies it. Patch 3 leaves a band out of the wiphy when
no channel of it is usable, which is what a limit to one band does to
the other two.

Questions:

- The parser is in the driver, 40 lines that cfg80211 already has in
  net/wireless/of.c, because nothing there takes a node or a single
  band. Would a cfg80211 helper for that be preferred, with ath12k as
  its first user?
- ar->freq_range is one range per radio, so a property that leaves a
  radio two pieces of one band gives it the span of both, and a second
  radio of the wiphy that serves the gap would not be picked for it.
  cfg80211 takes several ranges per radio; should ath12k keep a range
  per piece? I know of no board like that.
- ar->supports_6ghz, ah->use_6ghz_regd and what follows from them in
  ath12k_mac_hw_register() still go by what the firmware announces. On
  the board above the 2.4 GHz wiphy so keeps the 6 GHz feature flags
  without a 6 GHz band. Nothing came of it in the tests; say so if it
  should follow the limit.

Tests, on the IPQ5332 access point with OpenWrt (Linux 6.18, ath12k
from backports 7.2 with the same driver changes). On ath-next the
series is compile-tested only (x86_64, W=1, with and without
CONFIG_OF).

- The 2.4 GHz card, limited to 2.4 GHz, registers band 1 only, through
  regulatory changes and a forced firmware crash with an AP up.
- A limit that ends inside 5 GHz channel 52 (5265 MHz): the 5 GHz
  radio reports 5170-5250 MHz. v1 reported 5170-5265.
- A limit that leaves the dual-MAC card's 6 GHz radio no channel: with
  MLO, one wiphy with the 5 GHz band only; with MLO off (a module
  parameter added for the test only), two wiphys and one warning. v1
  failed there: a WARN in wiphy_register(), and both of the card's
  wiphys gone.
- No limit, and a limit to 5170-5330 MHz, on the dual-MAC card: the
  channel lists, 20 scans per radio with three APs up, and one forced
  firmware crash per card are as with v1.

OpenWrt's ath12k also carries two patches of its own for a pdev that
covers 5 and 6 GHz (the NAKed change linked below, in two parts). By
the code they do not act on the radios tested: the dual-MAC card has
one 5 GHz and one 6 GHz pdev, and the other card is limited to 2.4 GHz.

Not tested: a wiphy with the radios of more than one device, and two
radios of one wiphy in the same band. My boards have neither, so the
parts of patch 2 for them rest on reading the code.

dt_binding_check (dtschema 2026.9) passes for the four bindings, also
with the property added to their examples, and it reports a value of
three cells there.

The patches, their messages and this letter were written with Claude,
an AI coding assistant.

---
Changes in v2, from the Sashiko review of v1:
- Patch 1: qcom,qcn6432.yaml allows the property too; it sits after
  the resources of each node.
- Patch 2: the frequency range of a radio is narrowed to the channels
  the limit leaves, so a channel it disables, at the edge of a range,
  does not route to the radio. A radio that the limit keeps out of a
  band no longer sets up the wiphy's band, with its caps, before a
  radio that serves it.
- Patch 3: a wiphy whose bands the limit all empties keeps them and
  warns. With v1, wiphy_register() refused it and the group's other
  wiphys went with it.
- Not changed: a limit to 5 GHz on a pdev that covers 5 and 6 GHz
  leaves it no frequency range, so it does not start. ath12k sets such
  a pdev up for 6 GHz, and the change that would give it 5 GHz as well
  was NAKed as unsupported:
  https://lore.kernel.org/all/20250313-ath12-wideband-caps-v1-1-23ac4247cd8a@8devices.com/
- The AI disclosure is in this letter only, not in the changelogs.
- Rebased on ath-next.
- Link to v1: https://patch.msgid.link/20261210-b4-ath12k-of-freq-limit-v1-0-c20839fbc8f5@gmail.com

---
Christopher Griffin (3):
      dt-bindings: net: wireless: ath12k: allow ieee80211-freq-limit
      wifi: ath12k: support the DT ieee80211-freq-limit property
      wifi: ath12k: do not register a band without a usable channel

 .../bindings/net/wireless/qcom,ath12k-wsi.yaml     |   5 +
 .../bindings/net/wireless/qcom,ath12k.yaml         |   5 +
 .../bindings/net/wireless/qcom,ipq5332-wifi.yaml   |   5 +
 .../bindings/net/wireless/qcom,qcn6432.yaml        |   5 +
 drivers/net/wireless/ath/ath12k/core.c             |  48 +++++++
 drivers/net/wireless/ath/ath12k/core.h             |   7 +
 drivers/net/wireless/ath/ath12k/mac.c              | 148 ++++++++++++++++++++-
 7 files changed, 219 insertions(+), 4 deletions(-)
---
base-commit: 6c17058df51333bde765894cdb421862187d8c9d
change-id: 20261208-b4-ath12k-of-freq-limit-cd05d51136dd

Best regards,
--  
Christopher Griffin <christophergriffin05@gmail.com>

