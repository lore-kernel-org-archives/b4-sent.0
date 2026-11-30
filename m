From: Ahmet Zeren <niko3x@proton.me>
Subject: [PATCH RFT rtw-next v3 0/2] wifi: rtw88: honour rate, retries and
 bandwidth of injected frames
Date: Mon, 30 Nov 2026 23:35:56 +0300
Message-Id: <20261130-b4-rtw88-inject-v3-0-d79a5bd7f7b5@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3XOSw7CIBAG4Ks0rMUUiqW4cuUBjDvjoo/BYiI0g
 LWm6d0F3DQxLufx/TMzcmAVOLTPZmRhVE4ZHYpik6G2r/UNsOpCjWhOS0Ioww3D1r+qCit9h9b
 jTjaFzAXtalahoAYLUk0p8YJOx3PsBYA1TB5dvwvu2UQbc+O4V84b+04/jCTBv+dGgnMsOdtxY
 KIUlB0Ga7zR2wek9JGuPf/1NHrBc9IEXNTF2i/L8gEx8ZXMEQEAAA==
X-Change-ID: 20261124-b4-rtw88-inject-dfb3f092da48
To: Ping-Ke Shih <pkshih@realtek.com>
Cc: linux-wireless@vger.kernel.org, Luka Gejak <luka.gejak@linux.dev>, 
 Bitterblue Smith <rtl8821cerfe2@gmail.com>, Martin <martin@rfdeck.de>, 
 linux-kernel@vger.kernel.org, Ahmet Zeren <niko3x@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796070961; l=4366;
 i=niko3x@proton.me; s=20261119; h=from:subject:message-id;
 bh=QtwbxxT65rwygUNhlbaBIkw0Fig8bcMSFow4C/F6Cek=;
 b=ITIqkB2ZkhYrvjMhmhzgh5QUaFw1ouC7BsgTT+k+8ebtrUbkdfBYTIOGqbVKg5Y7qQc2T6wsf
 OTVobMOXhznDImmI+wggg0qTtepl5PVEbgtsv6Rj0nhv2Ja9f61DqVo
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

I have no rtw88 hardware. Luka tested v1, and Martin tested v2 on an
RTL8812AU (rtw88_8812au, USB, 5 GHz) against an unpatched build: the
rate, bandwidth and GI up to VHT MCS7 (1 and 2 streams), the retry
count and NO_ACK were honoured. Injected VHT MCS8 and MCS9 at 80 MHz
didn't go out. In station mode with fix_rate, MCS8 did go out with the
station's VHT rate ID, so v3 sets a VHT rate ID for injected VHT
frames; this is not tested yet. MCS9 with fix_rate didn't go out, and
once dropped the adapter off USB, so take care when testing it.

Testing the v3 changes on any rtw88 chip is welcome: injected VHT MCS8
and MCS9 frames, and the TX status of injected NO_ACK frames to an
absent station, which should now be reported as sent.

checkpatch --strict, W=1 and sparse are clean for each patch.

AI tool use (Documentation/process/generated-content.rst): the patches
were written with help from Claude Code (Claude Opus 5.5). It was asked
to apply the rtl8xxxu injection fixes to rtw88, using the rtw89
changes as a model, check the descriptor bits against rtl8xxxu, review
the result, and make the changes asked for in the review of v1 and v2.
I have reviewed the changes and take responsibility for them.

---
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
base-commit: ae6b9e98b9045e47f609ec2a8197a3f3109627cb
change-id: 20261124-b4-rtw88-inject-dfb3f092da48

Best regards,
--  
Ahmet Zeren <niko3x@proton.me>

