From: Yu Gao <SuperSkidder@qq.com>
Subject: [PATCH net v3 0/3] net: lapb: don't call the driver with LAPB
 locks held
Date: Wed, 02 Dec 2026 01:18:15 +0800
Message-Id: <20261202-lapb-unlock-v3-v3-0-65b6ce65141b@qq.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yWMwQ6CMBBEf4Xs2U2gjQT9FeOhLYtUcSG7hZgQ/
 t1WL5O8yczbQUkiKVyrHYS2qHHmDPZUQRgdPwhjnxlMbdomB05u8bjyNIcXbhab1vZDdznXxne
 QT4vQED8/4Q2YEtz/pa7+SSEVVZl5p4ReHIexVG+niQSO4wvRhNz3kAAAAA==
X-Change-ID: 20261202-lapb-unlock-v3-163df89502b8
To: Martin Schiller <ms@dev.tdt.de>, netdev@vger.kernel.org
Cc: Hillf Danton <hdanton@sina.com>, 
 "David S. Miller" <davem@davemloft.net>, Simon Horman <horms@kernel.org>, 
 Xie He <xie.he.0141@gmail.com>, Andrew Lunn <andrew+netdev@lunn.ch>, 
 Eric Dumazet <edumazet@kernel.org>, Jonathan Corbet <corbet@lwn.net>, 
 Willem de Bruijn <willemb@google.com>, 
 syzbot+8328573e4d0514392471@syzkaller.appspotmail.com, 
 linux-doc@vger.kernel.org, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, linux-x25@vger.kernel.org, 
 syzbot+059a2795ad4cff2a2695@syzkaller.appspotmail.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796145501; l=1840;
 i=SuperSkidder@qq.com; s=20261125; h=from:subject:message-id;
 bh=inLjHHJd/iLkHv67GqEdQbuicgWBvDTPNq696yANwxA=;
 b=ouXyNeH3gvJxcqWH2Rmf1MX0HzezGKPdnu3PKjhufLd+WFNGZjIXgKSmPNk2REiw7kj1Y0IhZ
 wDN+j5Hyuv5DQyu31t8g12Ug409UrPDxqOVbBiO81xVBztzRAhNHZgY
X-Developer-Key: i=SuperSkidder@qq.com; a=ed25519;
 pk=HtDU+fHDhp/b7yb+opRFNaSEtNxybJRlJ2dM9BnxMwU=
X-Endpoint-Received: by B4 Relay for SuperSkidder@qq.com/20261125 with auth_id=1634
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

syzbot reports two lock cycles between LAPB and lapbeth. LAPB calls
the driver's transmit callback with lapb->lock held, and a lapbeth
device on a tunnel that routes back into a lapbeth device re-enters
LAPB from there.

Patch 1 stops lapb_unregister() from holding lapb_list_lock while it
waits, patch 2 bounds lapbeth's receive queue, and patch 3 sends
frames after lapb->lock is dropped.

v3:
- cap the TX FIFO and limit each drain (Sashiko, Martin)
- add patch 2: lapbeth's rx_queue has no limit; with only patch 3
  applied, a SABM/DISC flood grew slab by about 200 MB in 150 s
- fix the schedule_tx() wording and document the new API (Sashiko)
- add __releases() to the lapb_tx_unlock() prototype (Sashiko)
- Link to v2: https://lore.kernel.org/all/tencent_3E0B7A77095DABF2713232EE51F7A334BF07@qq.com/
  (patches: https://lore.kernel.org/all/tencent_BFB53B9AEE4AF90B99337798FB43DACAC506@qq.com/)

v2:
- fix the lock order in LAPB instead of lapbeth (Willem)
- Link to v1: https://lore.kernel.org/all/tencent_AD34C10B65771ADD86725F3221EE31778507@qq.com/

---
Yu Gao (3):
      net: lapb: drop lapb_list_lock before waiting for users
      net: lapbether: bound the receive queue
      net: lapb: transmit frames outside the protocol lock

 Documentation/networking/lapb-module.rst |  31 ++++++++
 drivers/net/wan/lapbether.c              |  26 ++++++
 include/linux/lapb.h                     |   8 ++
 include/net/lapb.h                       |  13 +++
 net/lapb/lapb_iface.c                    | 131 +++++++++++++++++++++++++++----
 net/lapb/lapb_timer.c                    |   4 +-
 6 files changed, 194 insertions(+), 19 deletions(-)
---
base-commit: 8d7fe9885c62fc9a95bf55d9db244d9672a8aadc
change-id: 20261202-lapb-unlock-v3-163df89502b8

Best regards,
--  
Yu Gao <SuperSkidder@qq.com>

