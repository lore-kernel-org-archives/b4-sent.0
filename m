From: Ahmet Zeren <niko3x@proton.me>
Subject: [PATCH rtw-next v4 0/2] wifi: rtw88: honour rate, retries and
 bandwidth of injected frames
Date: Tue, 22 Dec 2026 00:37:09 +0300
Message-Id: <20261222-b4-rtw88-inject-v4-0-c9bf511b7e30@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3XNTQ6CMBAF4KuYrq3pH5S68h7GBaVTrYmFtBUxh
 LtbcEMkLl/mfW9GFCE4iOi4G1GA3kXX+hzEfoeaW+2vgJ3JGTHCSkqZwFrgkF5VhZ2/Q5OwsZp
 bopipRYWy6gJYNyyLZ5Sb2MOQ0OV7iU89o3lw7t5cTG14L897uoi/f3qKCbZSFBKEKhUTpy60q
 fWHByzrPVt7ufVs9koSqjPmNf/1fOU52XqevZGqLrSRVupi7adp+gCW0d80SgEAAA==
X-Change-ID: 20261124-b4-rtw88-inject-dfb3f092da48
To: Ping-Ke Shih <pkshih@realtek.com>
Cc: linux-wireless@vger.kernel.org, Luka Gejak <luka.gejak@linux.dev>, 
 Bitterblue Smith <rtl8821cerfe2@gmail.com>, Martin <martin@rfdeck.de>, 
 linux-kernel@vger.kernel.org, Ahmet Zeren <niko3x@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797889033; l=5174;
 i=niko3x@proton.me; s=20261119; h=from:subject:message-id;
 bh=9l/JRS703hCVBkFeSruR4traQJ3Iyu2DmHNkZOE7Vig=;
 b=sWo/+xFuRpPqYYSF38/lGjo14A8lHHBi9dSFwRBdpI2rLk+9jZ6cgXE7k3covWypAnMX3Md37
 XCjZrOrgeaxA9e1C2GxOVE1BJzp6phenaVS400OhZCmnwxHZvnPNiWw
X-Developer-Key: i=niko3x@proton.me; a=ed25519;
 pk=J4zNm2pudzQ/wF+pQ8xO+wW6jpcNa9EJ2C1g4DUAjhM=
X-Endpoint-Received: by B4 Relay for niko3x@proton.me/20261119 with auth_id=1575
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

rtw88 ignores most of the radiotap header of injected frames: the
firmware rate adaptation picks the rate, the frames are sent at 20 MHz,
and the radiotap retry count and NO_ACK have no effect. The same was
recently fixed in rtw89, and Ping-Ke agreed to take similar patches for
rtw88 in the thread "rtw88: injected frames ignore radiotap rate and
retry count".

Patch 1 uses the injected legacy, HT or VHT rate, bandwidth and guard
interval, without rate fallback, and a VHT rate ID for VHT rates.

Patch 2 programs the TX descriptor retry limit for injected frames, sets
max_rate_tries so the radiotap retry count is no longer clamped to zero,
and reports NO_ACK frames as such.

Apart from the TX status of NO_ACK frames, which also covers
non-injected group addressed frames, non-injected frames are not
affected. Injected frames without a radiotap rate keep the current rate
selection. Keeping the sequence number of injected management frames
(IEEE80211_TX_CTL_ASSIGN_SEQ, also done in rtw89) is not covered here.

I have no rtw88 hardware. Martin and Luka tested v3, and the code is
unchanged since:

- RTL8812AU (USB, channel 36, Martin): legacy, HT MCS7, VHT MCS7 NSS1,
  and VHT MCS8 NSS1 at 40 and 80 MHz go out as requested, the retry
  count is honoured exactly, and NO_ACK frames are reported as
  IEEE80211_TX_STAT_NOACK_TRANSMITTED. In one run VHT MCS8 at 80 MHz
  without retries did not arrive; this did not happen again. The
  receiver used for v3 did not see NSS2 frames; with v2 another
  receiver did.
- RTL8814AU (USB, 5 GHz, Martin): legacy, HT MCS7 and MCS15, VHT MCS7
  NSS1 and NSS2 at 80 MHz, VHT MCS8 at 40 MHz and the retry count work.
  VHT MCS8 at 80 MHz arrived only partly and VHT MCS7 NSS3 not at all.
  The TX report had the same status for the NSS3 frames, so on this chip
  it doesn't show whether a frame was on the air.
- RTL8723DU (USB, Luka): descriptor settings and TX status only, not
  over the air. NO_ACK frames are reported as
  IEEE80211_TX_STAT_NOACK_TRANSMITTED.

VHT MCS9 was not tested with v3. With v2 it didn't go out at 80 MHz on
the RTL8812AU, and in station mode with fix_rate it once dropped the
adapter off USB.

checkpatch --strict, W=1 and sparse are clean for each patch.

AI tool use (Documentation/process/generated-content.rst): the patches
were written with help from Claude Code (Claude Opus 5.5 and 5.6). It
was asked to apply the rtl8xxxu injection fixes to rtw88, using the
rtw89 changes as a model, check the descriptor bits against rtl8xxxu,
review the result, make the changes asked for in the review of v1 and
v2, and rebase the series and update its description for v4. I have
reviewed the changes and take responsibility for them.

---
Changes in v4:
- No code changes.
- Drop RFT, as v3 has been tested.
- Add Martin's Tested-by.
- Patch 2: the V1 "retry drop" status is now confirmed on the RTL8814AU,
  update the commit message.
- Rebased on rtw-next.
- Link to v3: https://patch.msgid.link/20261130-b4-rtw88-inject-v3-0-d79a5bd7f7b5@proton.me

Changes in v3:
- Patch 1: give injected VHT frames the VHT rate ID a station would
  get; with the legacy rate ID, VHT MCS8 did not go out on the
  RTL8812AU (Martin, Ping-Ke). get_rate_id() is made non-static and
  renamed to rtw_get_rate_id() for this.
- Patch 2: also report a NO_ACK frame as
  IEEE80211_TX_STAT_NOACK_TRANSMITTED when it hit the retry limit, in
  both TX report versions, but not when it was dropped for its life
  time or by the MAC. Martin found that unacked NO_ACK frames end with
  "retry over", and Ping-Ke explained the report status values.
- Martin's Tested-by for v2 is not carried over, as both patches
  changed.
- Rebased on rtw-next.
- Link to v2: https://patch.msgid.link/20261127-b4-rtw88-inject-v2-0-f9701b9243a3@proton.me

Changes in v2:
- Patch 2: program the radiotap retry count only when the frame has a
  usable radiotap rate (Luka).
- Patch 2: in the TX report, set IEEE80211_TX_STAT_NOACK_TRANSMITTED
  instead of IEEE80211_TX_STAT_ACK for NO_ACK frames that were sent,
  including group addressed frames (Luka).
- Patch 2: limit max_rate_tries by both the descriptor retry limit and
  IEEE80211_MAX_TX_RETRY.
- Patch 1: no change; DATA_SC stays zero, Luka's hardware test supports
  that REG_DATA_SC is used for frames narrower than the channel.
- Link to v1: https://patch.msgid.link/20261124-b4-rtw88-inject-v1-0-f7457e496924@proton.me

---
Ahmet Zeren (2):
      wifi: rtw88: use the rate, bandwidth and GI of injected frames
      wifi: rtw88: honour the retry count and NO_ACK of injected frames

 drivers/net/wireless/realtek/rtw88/fw.h   |  2 +
 drivers/net/wireless/realtek/rtw88/main.c |  5 ++-
 drivers/net/wireless/realtek/rtw88/main.h |  4 ++
 drivers/net/wireless/realtek/rtw88/tx.c   | 62 +++++++++++++++++++++++++++++--
 drivers/net/wireless/realtek/rtw88/tx.h   |  2 +
 5 files changed, 69 insertions(+), 6 deletions(-)
---
base-commit: f5a117028015ec3f135673e3c2584df4a1c9a238
change-id: 20261124-b4-rtw88-inject-dfb3f092da48

Best regards,
--  
Ahmet Zeren <niko3x@proton.me>

