From: Matt Cabrices <mattcabrices@gmail.com>
Subject: [PATCH bluetooth-next 0/3] Bluetooth: L2CAP: Fix the reassembly of
 received frames
Date: Sun, 27 Dec 2026 19:37:55 -0500
Message-Id: <20261227-bluetooth-l2cap-reassembly-v1-0-d57f96131c07@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/0WNQQrCMBREr1L+2kATJIJXERc/cWojMSn5aamU3
 t2oC5ePx7zZSFAChM7dRgVLkJBTA33oyI+c7lDh1phMb6w25qRcnFFzrqOKxvOkClgETxdfyvP
 R2561HRjUAlPBENZv/EL/XcJa6frzMrsHfP080L6/ARaGkEWOAAAA
X-Change-ID: 20261227-bluetooth-l2cap-reassembly-ca4c60a16fae
To: Marcel Holtmann <marcel@holtmann.org>, 
 Luiz Augusto von Dentz <luiz.dentz@gmail.com>
Cc: linux-bluetooth@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Haipeng Lin <jimmie.lin@gmail.com>, stable@vger.kernel.org, 
 Matt Cabrices <mattcabrices@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798418275; l=1438;
 i=mattcabrices@gmail.com; s=20261227; h=from:subject:message-id;
 bh=HdvOgbpf7Grps5MYRjWYFK+P25MDuFQE7HcO8y39QgE=;
 b=Dm3+m4evbMmwvDzTRP2iRL+NZ/l3/KCQx7tEwq8hFh8bpzLgyIcVZe2xpHrN9lwSc+lYMAVHB
 /NzB2fw4/ycCxNZ46zXwW2wndZgDj40QxZ/6FSUde5q6ZQquKtKEvHo
X-Developer-Key: i=mattcabrices@gmail.com; a=ed25519;
 pk=O3EYwFJ6RGuQV3rCuhEBLpdFyMKFDsZy/HLXUaj1LU8=
X-Endpoint-Received: by B4 Relay for mattcabrices@gmail.com/20261227 with auth_id=2005
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Three bugs in how l2cap_recv_acldata() puts fragments together: a pending
frame is used after l2cap_conn_del() freed it (patch 1), and frames are lost
if they are close to 64 KiB (patch 2), or if their length field is split
and they do not fit into the first buffer (patch 3).

All three were found in a review of the code, not in use. They were
reproduced under QEMU and on an MT6835 tablet with a virtual controller, a
small test module. Of 18 long frames, 4 were answered before and 18 after.
For patch 1 the module has to force the timing. No real device that sends
such frames was tried. I can post the module if it is of use.

The tablet runs 7.4 with Haipeng Lin's port. The code in question is the same
there as in bluetooth-next, apart from line numbers.

The patches, tests and changelogs were written with Claude (Anthropic), and
Gemini (Google) found the bugs. The patches say so.

---
Matt Cabrices (3):
      Bluetooth: L2CAP: Fix use-after-free when data arrives during disconnect
      Bluetooth: L2CAP: Fix reassembly of frames close to 64 KiB
      Bluetooth: L2CAP: Fix length of frames whose length field is split

 net/bluetooth/l2cap_core.c | 11 +++++++----
 1 file changed, 7 insertions(+), 4 deletions(-)
---
base-commit: 0c7c851510a20a7151e0df64861ed380f17e07dc
change-id: 20261227-bluetooth-l2cap-reassembly-ca4c60a16fae

Best regards,
--  
Matt Cabrices <mattcabrices@gmail.com>

