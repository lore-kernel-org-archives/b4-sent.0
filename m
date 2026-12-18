From: Bryam Vargas <hexlabsecurity@proton.me>
Subject: [PATCH wireless 0/3] wifi: end scheduled scans whose stop fails at
 interface close
Date: Fri, 18 Dec 2026 14:02:40 -0500
Message-Id: <20261218-b4-disp-7d662483-v1-0-c7f5badeed9b@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMwQ6CMBAFf4Xs2U3oUivxV4wHSp+6xiDpopIQ/
 p2qx8lkZiFDVhgdq4Uy3mr6HAq4XUX9rRuuYE2FSWoJTlzL0XNSG/mQQhDfNuz3se6cR4Q0VLI
 x46Lzb3mij2Y8YEbnv7FXvKOfvkda1w3w/ITUfgAAAA==
X-Change-ID: 20261218-b4-disp-7d662483-45b0a14ebe23
To: Johannes Berg <johannes@sipsolutions.net>
Cc: Luciano Coelho <coelho@ti.com>, Eliad Peller <eliad@wizery.com>, 
 "John W. Linville" <linville@tuxdriver.com>, linux-wireless@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797620561; l=2364;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=AO2bDEy89Kv79+aMjck/VdhDxblge++KuyLUSr6dFQY=;
 b=9y04ke7W8bRuyNm9+p28AH6BDgL/1qdETUE8UKfvRIJSxDbcIFcJf32D+Dz2rUV5Ihrw9eQbO
 1b5qTZXjHCOByGPNswlVIKHehjjceITaGS+Dua6TK01P1sVNiHk8WZQ
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When stopping a scheduled scan fails at interface close, cfg80211
keeps the request and its req->dev, and mac80211 keeps
local->sched_scan_sdata. Nothing clears them when the interface is
then deleted while the wiphy stays. Later reads hit freed memory.
Two were measured: a stop requested on another interface, and
mac80211's RX path when a probe response arrives. Starting a
scheduled scan needs CAP_NET_ADMIN. The series does not change which
interface types may start one.

Two ways in, both measured under KASAN (see 1/3's notes):
  - an AP interface with a scheduled scan is closed and deleted, with
    no fault on the device. Before ndo_stop, cfg80211 stops scheduled
    scans only for stations and P2P clients. The stop at NETDEV_DOWN
    comes after the interface has left the driver, and fails.
  - a driver's stop op returns an error at close. mt76's stop ops do.
    A series on the list makes them return 0 [1]. That series does not
    change the AP case, which needs no driver fault.

  1/3  mac80211: end a scheduled scan when its interface is stopped
  2/3  cfg80211: stop scheduled scans of every interface type on leave
  3/3  cfg80211: remove a sched scan request whose stop fails at close

1/3 alone closes both ways in for mac80211 drivers. 2/3 makes the stop
happen while the interface is still in the driver. 3/3 is for a driver
whose stop fails both at NETDEV_GOING_DOWN and at NETDEV_DOWN. By
reading, I found no such driver in the tree. Such a driver would keep
a request whose req->dev points to a freed netdev. With 1/3, no
mac80211 driver reaches the removal in 3/3. Without 1/3, 3/3 still
leaves mac80211's pointer behind.

[1] https://lore.kernel.org/all/20261218-b4-disp-2d130fbf-v2-0-a7e077da80eb@proton.me/

---
Bryam Vargas (3):
      wifi: mac80211: end a scheduled scan when its interface is stopped
      wifi: cfg80211: stop scheduled scans of every interface type on leave
      wifi: cfg80211: remove a sched scan request whose stop fails at close

 net/mac80211/iface.c | 15 +++++++++++++++
 net/wireless/core.c  | 33 +++++++++++++++++++++++++--------
 2 files changed, 40 insertions(+), 8 deletions(-)
---
base-commit: 93204efc930bd7e1d6c4ac323e77b7d1bd856023
change-id: 20261218-b4-disp-7d662483-45b0a14ebe23

Best regards,
--  
Bryam Vargas <hexlabsecurity@proton.me>

