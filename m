From: Fil Dunsky <filipp.dunsky@gmail.com>
Subject: [PATCH net-next v13 0/3] Add Cortina Systems CS7542 network engine
 support
Date: Thu, 10 Dec 2026 14:05:38 +0300
Message-Id: <20261210-b4-cs7542-ethernet-v13-0-025bff965171@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/33S7YrcIBQG4FsZ8rsWv/UMpfQ+Sn/o8biT0sm0M
 Rt2Webea9ItlYwUQiBGH4++520oNI9UhvPpbZhpHct4m+qHUB9OA17C9ERsTHVgkFxaIaRiUTM
 szmjJaLnQPNHCDKAwKaIjR0Nd+HOmPL7s6tdhmzDRyzJ8+/OnPMfvhMtmvs+d6ddz3Xh5XxBDI
 Ya363VczicJMiBECyoHjhiNFiHWN1oevOGuPkjK6o26UilhL/h8+rTXK7n/W2x5LXib2OoYZ6A
 jqmi8Beu/PF3D+ONj3e/zXuFlLMttft0vZBV7Qf87+iqql1M05FEmwxtv51bZEqZLyEokTkGhp
 aicORKqJWyXUJWoCZiknCQR05HQLeG6hK4EBZ08JktZPBzE/CMkF13CVIIjd5ABfRTxSNiWkF3
 CViJ4FMAN5QD5SLiW6Cfi9ruAYHN2EcEeCd8Sukv4SuhopUGCTF4eCWiJfqhQCZ9jdqSU0OEhV
 MFbo5+q4FtnOB8ANdTmgAdEtEg/V7F1KAbKnlLQENQDIlsE+sjWo8rXHpegpeCiRe73+29B0GY
 uSAQAAA==
X-Change-ID: 20261123-b4-cs7542-ethernet-59c15dbc7e7e
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Linus Walleij <linusw@kernel.org>
Cc: Philipp Zabel <p.zabel@pengutronix.de>, 
 Hans Ulli Kroll <ulli.kroll@googlemail.com>, 
 Russell King <linux@armlinux.org.uk>, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, Willem de Bruijn <willemb@google.com>, 
 netdev@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796900738; l=3073;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=OEbdX4KSqzLrITYBFKza6WBmS11iFK5Yzp6hHoa2XbI=;
 b=9/H5GoyEf8SIczi4VTs+2rH/OeyOdCQiLDhsLn3lOZn6bN5iBkDcBpZu3ekI4aFHWVzu5P3x4
 2rgoE/OgiopC5S52vBaSc8bnYsrgmoMJ1cw0aAYsEmreFn7sNkN0Ljt
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds the three-GMAC network engine used by Cortina CS7542.
It requires the reset IDs and provider from CS7542 global-controls v7.

Tested on Almond+ with separate GMACs for LAN1 and WAN and the 2-byte
QCA tag. Bidirectional TCP on both ports passed payload checks before
and after closing and reopening both ports, with no RX or FIFO errors.
Both fixed links reported RX-only PAUSE. NAND was read-only.

Changes in v13:
- Refer to global-controls v7 in the binding and describe hardware.
- Depend on RESET_CONTROLLER and gate the driver on CS7542 or
  COMPILE_TEST.
- Validate a descriptor's whole list of RX buffers before claiming any
  of them. Refuse to reopen RX after loss of ownership until the engine
  has been reset by rebinding the driver.
- Keep carrier and link GPIO handling in phylink. Apply RX-only PAUSE
  to full-duplex asymmetric fixed links in the MAC.
- Preserve the queue manager's unused MTU field; document the hardware
  XRAM packet-disable sequence and the VOQ destination encoding.
- Recheck the XRAM write pointer before completing NAPI; batch the
  QM FIFO writes, retry immediately when the software budget is spent
  and keep RX interrupt coalescing disabled.

Series dependencies: https://patch.msgid.link/20261208-cs7542-syscon-v7-0-94bc3b586968@gmail.com
Link to v12: https://patch.msgid.link/20261209-b4-cs7542-ethernet-v12-0-388c22942101@gmail.com
DT review: https://patch.msgid.link/179689732708.3148.2299114981460369238@kernel.org
Driver reviews: https://patch.msgid.link/179689732872.3148.17122942525698617707@kernel.org
                https://patch.msgid.link/sashiko-outbox-260827@kernel.org

---
Fil Dunsky (3):
      dt-bindings: net: Add Cortina CS7542 network engine
      net: cortina: Add CS7542 CPU network datapath
      MAINTAINERS: Add CS7542 network engine support

 .../bindings/net/cortina,cs7542-ethernet.yaml      |  157 ++
 MAINTAINERS                                        |    7 +
 drivers/net/ethernet/cortina/Kconfig               |   15 +
 drivers/net/ethernet/cortina/Makefile              |    3 +
 drivers/net/ethernet/cortina/cs752x_fe.c           |  475 +++++
 drivers/net/ethernet/cortina/cs752x_ne.c           | 2097 ++++++++++++++++++++
 drivers/net/ethernet/cortina/cs752x_ne.h           |   13 +
 drivers/net/ethernet/cortina/cs752x_sch_tm.c       |  690 +++++++
 8 files changed, 3457 insertions(+)
---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261123-b4-cs7542-ethernet-59c15dbc7e7e
prerequisite-message-id: <20261208-cs7542-syscon-v7-0-94bc3b586968@gmail.com>
prerequisite-patch-id: 27fe25055bcadb3c3fbc8b6788f31c2fb791df38
prerequisite-patch-id: 3a72bfb97a8b8d54a532e67116fac24ef8e4cddf
prerequisite-patch-id: ba09f70c0f7c0acf2fe012c5ef8e06a05710657a
prerequisite-patch-id: 66fccae72a8f951ac0ee182490e98543af29bd89
prerequisite-patch-id: 7fbe9405265ef3d1ec62811415a46c0061afd7c8
prerequisite-patch-id: dc663ae1878ed0321a83eb8062ecf4fc379f122b

Best regards,
--  
Fil Dunsky <filipp.dunsky@gmail.com>

