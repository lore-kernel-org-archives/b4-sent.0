From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Subject: [PATCH net 0/5] net: free per-open allocations and interrupts
Date: Tue, 01 Dec 2026 23:13:36 +0400
Message-Id: <20261201-s2p-lpr-net-v1-0-6d9279b0f3f1@mbzuai.ac.ae>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWM0QqDMBAEf0X2uQdJFFv6K9KHai7tlRJDzoog/
 rupPs6yMyuUs7DiXq3IPIvKGAvYS4Xh/YwvJvGF4YxrrTOW1CX6pkyRJwoh+OvNNN72NYqRMgd
 ZjlqHcsDjHPXXf3iY/h1s2w6+j9XGdAAAAA==
X-Change-ID: 20261201-s2p-lpr-net-fffd7804d1b3
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Michal Simek <michal.simek@amd.com>, Esben Haabendal <esben@geanix.com>, 
 David Heidelberg <david@ixit.cz>, Jialu Xu <xujialu@vimux.org>, 
 Linus Walleij <linusw@kernel.org>, 
 Bartosz Golaszewski <bartosz.golaszewski@oss.qualcomm.com>, 
 Byungho An <bh74.an@samsung.com>, 
 =?utf-8?q?Niklas_S=C3=B6derlund?= <niklas.soderlund@ragnatech.se>
Cc: =?utf-8?q?Niklas_S=C3=B6derlund?= <niklas.soderlund+renesas@ragnatech.se>, 
 Andrew Lunn <andrew@lunn.ch>, netdev@vger.kernel.org, 
 linux-renesas-soc@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 oe-linux-nfc@lists.linux.dev, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152419; l=1740;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=8Rz9g3SoHlzBnht1qPJtPovL98qLM94lScuSk3Yr2/Q=;
 b=MXBK/0ra2cs/3aZ+7QmFwsBUk2ILO0k47+Zitp+Q8olYbBU8pL4aAIisRhiv4w2CCB4+YHXZU
 XUdDSNVxjHzAmjvVi+PKgof7LCH4y+w82J3uIViQ61Uvj7CD5L/D9z+
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These drivers allocate memory or request interrupts with devm in
ndo_open or in the line discipline open, so every open leaves them
behind until the device is unbound. In sxgbe every open after the
first one then fails with -EBUSY.

I found this with spec2patch. I model-checked the probe and remove paths
of the driver with CBMC against formal specifications of the kernel APIs
it calls. The specifications are checked against the kernel source, and
some of them are proved in Rocq against a transcription of the kernel
code. I also checked lock usage separately. With the help of an AI
coding assistant (Claude); I reviewed the analysis and the fix.
Compile-tested only, not tested on hardware.

The other 2014 sxgbe authors' addresses are no longer valid, so they are
not in Cc.

To: Niklas Söderlund <niklas.soderlund@ragnatech.se>

---
Arina Kharlamova (5):
      net: rtsn: fix irq name leak in rtsn_request_irq()
      net: sxgbe: free the interrupts in sxgbe_release()
      net: sxgbe: free the TX ring arrays in free_tx_ring()
      net: ll_temac: fix rx_skb leak in temac_dma_bd_init()
      nfc: nfcmrvl: do not use devres for the reset GPIO

 drivers/net/ethernet/renesas/rtsn.c             | 13 +++---
 drivers/net/ethernet/samsung/sxgbe/sxgbe_main.c | 60 +++++++++++++++++--------
 drivers/net/ethernet/xilinx/ll_temac_main.c     |  8 ++--
 drivers/nfc/nfcmrvl/main.c                      |  9 +++-
 drivers/nfc/nfcmrvl/uart.c                      | 15 +++----
 5 files changed, 67 insertions(+), 38 deletions(-)
---
base-commit: c712df600d056cc35ef7621e43c8e12513bae886
change-id: 20261201-s2p-lpr-net-fffd7804d1b3

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

