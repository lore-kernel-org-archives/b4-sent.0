From: Will Martindale <wmartindale@gmail.com>
Subject: [PATCH 0/2] arm64: dts: broadcom: bcm2712: rpi-5: Pass the Wi-Fi
 and Bluetooth addresses
Date: Fri, 11 Dec 2026 10:14:48 -0800
Message-Id: <20261211-rpi5-wifi-bt-address-v1-0-63c92e781bb8@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMwQ6CMAyA4VchPdtkW+IkvorhwNZO6gFJi2hCe
 HcHHL/D/69grMIG92YF5UVM3mOFvzSQh358MgpVQ3Ah+uA96iRX/EoRTDP2RMpm6CJxdO0tUS5
 Q00m5yO/YPrrT9kkvzvP+gm37A0ZoNwV4AAAA
X-Change-ID: 20261211-rpi5-wifi-bt-address-06de6087bdcf
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Florian Fainelli <florian.fainelli@broadcom.com>, 
 Broadcom internal kernel review list <bcm-kernel-feedback-list@broadcom.com>
Cc: devicetree@vger.kernel.org, linux-rpi-kernel@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, Stefan Wahren <wahrenst@gmx.net>, 
 "Ivan T. Ivanov" <iivanov@suse.de>, 
 Andrea della Porta <andrea.porta@suse.com>, 
 Stanimir Varbanov <svarbanov@suse.de>, 
 Peter Robinson <pbrobinson@gmail.com>, Phil Elwell <phil@raspberrypi.com>, 
 Dave Stevenson <dave.stevenson@raspberrypi.com>, 
 linux-kernel@vger.kernel.org, Will Martindale <wmartindale@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797012894; l=4153;
 i=wmartindale@gmail.com; s=20261211; h=from:subject:message-id;
 bh=1MoYuOq7Z6pZ2Yfa9g8oc7w2lYHhtN2sirRPJdLbNA8=;
 b=AQ2O1uelKf7hDMf6oQf8MFnSeCcA3b6oFnqC6KiLDNvRe4qU01fkZA7Ckz+qyLROFwmBRYhO+
 boeUxGRSrAQANOm1jDrsfTDJO4i7zKrBWDctSKBTIONcRFVqWkyGZqa
X-Developer-Key: i=wmartindale@gmail.com; a=ed25519;
 pk=9AYVTFwIAYubaIQFzHClG/JF10FmJwR8KY7CJ9qkaFs=
X-Endpoint-Received: by B4 Relay for wmartindale@gmail.com/20261211 with auth_id=1846
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Raspberry Pi bootloader passes the board's Wi-Fi and Bluetooth
addresses to the kernel in the local-mac-address and local-bd-address
properties of the nodes that the wifi0 and bluetooth aliases point to.
It fills in a property that is already there and does not create one.
The Raspberry Pi 5 device tree has neither the aliases nor the
properties, so every board has the same Wi-Fi address
(b8:27:eb:74:f2:6c, from the NVRAM file in linux-firmware) and the same
Bluetooth address (43:45:C0:00:1F:AC, the BCM4345C0 default).

Patch 1 is the Wi-Fi half. It stands on its own, has an effect today
and carries a Fixes tag.

Patch 2 is the Bluetooth half. It depends on two changes that are in
linux-next (ids as of next-20261210) and not yet in mainline, so it has
no Fixes tag and is not meant for stable:

  6154ee87a3e4 ("dt-bindings: bluetooth: brcm: Allow a platform BD
  address"). Without it dtbs_check rejects local-bd-address in this
  node.

  e0658261d1d2 ("Bluetooth: btbcm: Add default address for BCM4345C0").
  It makes the kernel use the property on this board. With it and no
  valid local-bd-address the controller is left unconfigured, as far as
  I can tell from hci_bcm.c and hci_sync.c, so it may be worth having
  patch 2 in the same release.

Tested on a Raspberry Pi 5 Model B Rev 1.0 (8 GB, BCM2712 C1, bootloader
2025-05-08) with v7.3.6, the DTB loaded by the Raspberry Pi bootloader
and the kernel started through EDK2:

  unpatched:     neither property; Wi-Fi address b8:27:eb:74:f2:6c
  aliases only:  the same, the bootloader creates neither property
  both patches:  the bootloader fills in both properties. The Wi-Fi
                 interface has the address from local-mac-address (the
                 Ethernet address + 1) and connects with it.
                 local-bd-address holds the Ethernet address + 2, least
                 significant byte first.

Patch 1 was not booted on its own. The Bluetooth half is not tested
beyond the property being filled in: v7.3.6 does not read
local-bd-address on this board, and I have not booted linux-next. I
have no D0 board to boot.

dtbs_check (dtschema 2026.12) for bcm2712-rpi-5-b.dtb and
bcm2712-d-rpi-5-b.dtb:

  next-20261210: no warnings before the series, none after patch 1,
                 none after patch 2
  v7.3.6:        no new warning after patch 1. Patch 2 adds "Unevaluated
                 properties are not allowed ('local-bd-address' was
                 unexpected)" for both, as expected without
                 6154ee87a3e4.

With a wifi0 alias systemd (262 here) names the interface wld0 instead
of wlan0.

Both all-zero properties were in the first posting of these nodes [2]
[3]. A review comment on each asked to drop them, dtbs_check rejected
local-bd-address at the time, and the nodes were merged without them.
They turn out to be needed: the "aliases only" result above shows that
the bootloader does not create them. The Raspberry Pi kernel tree
(rpi-6.12.y) has both aliases and both properties.

This touches the aliases node that "arm64: dts: broadcom: reorganise the
bcm2712 dts" [1] moves to bcm2712-rpi.dtsi. I am happy to rebase onto
that series if it goes in first.

An AI coding assistant (Claude) helped me find the cause and write these
patches. The tests above were run on my own board.

[1] https://lore.kernel.org/all/20261209153639.727669-1-pbrobinson@gmail.com/
[2] https://lore.kernel.org/all/20240731062814.215833-7-iivanov@suse.de/
[3] https://lore.kernel.org/all/20240731062814.215833-8-iivanov@suse.de/

Signed-off-by: Will Martindale <wmartindale@gmail.com>
---
Will Martindale (2):
      arm64: dts: broadcom: bcm2712: rpi-5: Add wifi0 alias and local-mac-address
      arm64: dts: broadcom: bcm2712: rpi-5: Add bluetooth alias and local-bd-address

 arch/arm64/boot/dts/broadcom/bcm2712-rpi-5-b-base.dtsi | 4 ++++
 1 file changed, 4 insertions(+)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261211-rpi5-wifi-bt-address-06de6087bdcf

Best regards,
--  
Will Martindale <wmartindale@gmail.com>

