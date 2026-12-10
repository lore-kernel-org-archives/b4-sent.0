From: Christopher Griffin <christophergriffin05@gmail.com>
Subject: [PATCH RFC ath-next 0/3] wifi: ath12k: the DT ieee80211-freq-limit
 property, per device
Date: Thu, 10 Dec 2026 12:04:09 -0600
Message-Id: <20261210-b4-ath12k-of-freq-limit-v1-0-c20839fbc8f5@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAJnpGmsC/yWMywrCMBBFf6XM2oFMtEXcCn6AW3HRZiZ2fKSaR
 CmU/rupLs/lnjNBkqiSYFdNEOWjSYdQgFYVuL4NF0HlwmCNbciaLXYbbHNP9oaDRx/lhXd9aEb
 HpuaaaN0wQ7GfUbyOv/IJjof9shURg4wZzv9DendXcXnpwzx/AaUPuOSMAAAA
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796925849; l=4122;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=DrHU99min0CA9/1wsB5vKrEhMzBTsdisOlJBsMc9xCQ=;
 b=RPDrcl8EaOOsH9xXtv9fjeuCPqBga+7lxMWjqbxV0wrdRD10rE5NXibVtT+liL0JuBAlnv19B
 lP2ZWNdOpexDNsWdouJwo6REhHismKgyFOULse28xpRK4Du8Bc2GZ31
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

Patch 1 lets the three ath12k bindings carry the property. Patch 2
reads it and applies it. Patch 3 leaves a band out of the wiphy when
no channel of it is usable, which is what a limit to one band does to
the other two.

Questions:

- The parser is in the driver, 40 lines that cfg80211 already has in
  net/wireless/of.c, because nothing there takes a node or a single
  band. Would a cfg80211 helper for that be preferred, with ath12k as
  its first user?
- ar->freq_range is one range per radio, so a property with two
  ranges in one radio's spectrum gives the hull of what is left. The
  channels between are disabled in the band, but a second radio of the
  wiphy that serves them would not be picked for them. I know of no
  board like that.
- ar->supports_6ghz, ah->use_6ghz_regd and what follows from them in
  ath12k_mac_hw_register() still go by what the firmware announces. On
  the board above the 2.4 GHz wiphy so keeps the 6 GHz feature flags
  without a 6 GHz band. Nothing came of it in the tests; say so if it
  should follow the limit.

Tests, on the IPQ5332 access point with OpenWrt (Linux 6.18, ath12k
from backports 7.2 with the same two driver changes). On ath-next the
series is compile-tested only (x86_64, W=1, with and without
CONFIG_OF).

- <2400000 2500000> on the 2.4 GHz card, no property on the dual-MAC
  card. The 2.4 GHz card registers the 2.4 GHz band and no other. The
  channel lists of the dual-MAC card are those it had without the
  series. An AP on each of the three radios and 20 scans on each: no
  firmware assert in 60 scans. "iw reg set" to another country and
  back, and one forced firmware crash per card: the bands and the
  disabled channels stay as they were.
- The same, and <5170000 5330000>, <5925000 7125000> on the dual-MAC
  card. Its 5 GHz channels 36 to 64 stay enabled, 100 to 177 are
  disabled, the 6 GHz band is unchanged, and the wiphy reports 5170
  to 5330 MHz as the frequency range of the 5 GHz radio (5170 to 5835
  MHz without the property). Again 60 scans without an assert.

Not tested: a wiphy with the radios of more than one device, which is
the case the per-device form is for. Both of my boards register one
wiphy per card.

dt_binding_check (dtschema 2026.9) passes for the three bindings, also
with the property added to their examples, and it reports a value of
three cells there.

---
Christopher Griffin (3):
      dt-bindings: net: wireless: ath12k: allow ieee80211-freq-limit
      wifi: ath12k: support the DT ieee80211-freq-limit property
      wifi: ath12k: do not register a band without a usable channel

 .../bindings/net/wireless/qcom,ath12k-wsi.yaml     |  5 ++
 .../bindings/net/wireless/qcom,ath12k.yaml         |  5 ++
 .../bindings/net/wireless/qcom,ipq5332-wifi.yaml   |  5 ++
 drivers/net/wireless/ath/ath12k/core.c             | 48 +++++++++++
 drivers/net/wireless/ath/ath12k/core.h             |  7 ++
 drivers/net/wireless/ath/ath12k/mac.c              | 98 ++++++++++++++++++++++
 6 files changed, 168 insertions(+)
---
base-commit: 3a63af4482e09a10b0084e6b0d974f3767247e61
change-id: 20261208-b4-ath12k-of-freq-limit-cd05d51136dd

Best regards,
--  
Christopher Griffin <christophergriffin05@gmail.com>

