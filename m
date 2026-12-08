From: Michael Reeves <michael.reeves077@gmail.com>
Subject: [PATCH wireless-next v2 0/4] wifi: brcmfmac: Add support for 6 GHz
 operation
Date: Tue, 08 Dec 2026 11:05:16 +0000
Message-Id: <20261208-6ghz-v2-0-0b38e2811716@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/1WNzQ6CMBCEX4Xs2ZoWtPycfA/DoZQV1kAxXUSU8
 O4WPHn8MjPfLMDoCRmKaAGPEzENLkB8iMC2xjUoqA4MsYy1UioRumk/wmT1OUtNlViLEKoPjze
 ad80VXuSxQ2bhcB6h/MX8rO5ox021DVricfDv/XZS++z/YVJCClnlRqd4UonJL01vqDvaoYdyX
 dcvGvC27rkAAAA=
X-Change-ID: 20261113-6ghz-a8d587ab3cce
To: Arend van Spriel <arend.vanspriel@broadcom.com>
Cc: asahi@lists.linux.dev, linux-wireless@vger.kernel.org, 
 brcm80211@lists.linux.dev, brcm80211-dev-list.pdl@broadcom.com, 
 linux-kernel@vger.kernel.org, Michael Reeves <michael.reeves077@gmail.com>, 
 Daniel Berlin <dberlin@dberlin.org>, Yureka Lilian <yureka@cyberchaos.dev>, 
 Neal Gompa <neal@gompa.dev>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796727918; l=2223;
 i=michael.reeves077@gmail.com; s=20261107; h=from:subject:message-id;
 bh=9kAwzZaNAZqVanPiPf4iEHrvmJJ3BtJwyQm3A7l57yo=;
 b=CyP99OhNVw1U7XMa7zTxTh1Tk3njLxQbp4isxwXINfm99hhKu9pSHe3FzmJU0cFWHUmDFRBIQ
 vRfmtOQ5AzuAbna0ixV+EJJFxvf+Bh8KhDlBfbHmqjkhZyIoT/29IGz
X-Developer-Key: i=michael.reeves077@gmail.com; a=ed25519;
 pk=ykwkLcuByJYb/cdLc2UuoYP03pIzwrscEZg30+4tJL8=
X-Endpoint-Received: by B4 Relay for michael.reeves077@gmail.com/20261107 with auth_id=1442
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hi Arend, all,

This series adds support for 6 GHz (Wi-Fi 6E) operation to brcmfmac.

It includes HE capability advertisement, 6 GHz chanspec and band
handling and PNO version 3 support. The PNO support is required to avoid
channel-number collisions with 2.4/5 GHz during scheduled scans.

It is adapted from our downstream work in the Asahi kernel by Daniel
Berlin, but reworked to make the code cleaner and more maintainable.

As I don't have a 6 GHz AP to test with, Yureka Lilian tested this
series on my behalf, on her Apple Silicon M3 Mac (BCM4388). Connection
and use of a 6 GHz network was successful, without regressions on 2.4 
GHz or 5 GHz operation.

Thank you for your time,
Michael

Signed-off-by: Michael Reeves <michael.reeves077@gmail.com>
---
Changes in v2:
- Rebased onto latest wireless-next.
- Picked up Reviewed-by tag from Neal Gompa.
- Fixed sparse & kdoc warnings.
- Fixed various minor issues raised by Sashiko review.
- Wrap lines to stay within 80 columns.
- Link to v1: https://patch.msgid.link/20261113-6ghz-v1-0-0b9a67e413a9@gmail.com

---
Daniel Berlin (2):
      wifi: brcmfmac: Add support for 6 GHz chanspecs
      wifi: brcmfmac: Add support for the 6 GHz band

Michael Reeves (2):
      wifi: brcmfmac: Advertise HE capabilities
      wifi: brcmfmac: Add support for PNO version 3

 .../broadcom/brcm80211/brcmfmac/cfg80211.c         | 513 +++++++++++++++------
 .../broadcom/brcm80211/brcmfmac/cfg80211.h         |  14 +
 .../broadcom/brcm80211/brcmfmac/cyw/core.c         |   4 +-
 .../broadcom/brcm80211/brcmfmac/fwil_types.h       |  68 +++
 .../net/wireless/broadcom/brcm80211/brcmfmac/p2p.c |  14 +-
 .../net/wireless/broadcom/brcm80211/brcmfmac/pno.c | 153 +++++-
 .../net/wireless/broadcom/brcm80211/brcmfmac/pno.h |  45 +-
 .../net/wireless/broadcom/brcm80211/brcmutil/d11.c |   7 +-
 .../broadcom/brcm80211/include/brcmu_d11.h         |   3 +-
 .../broadcom/brcm80211/include/brcmu_wifi.h        |   1 +
 10 files changed, 643 insertions(+), 179 deletions(-)
---
base-commit: 59b2054f5e1d7f845a07df1504977a05a0c34e8a
change-id: 20261113-6ghz-a8d587ab3cce

Best regards,
--  
Michael Reeves <michael.reeves077@gmail.com>

