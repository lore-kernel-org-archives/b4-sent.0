From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Subject: [PATCH net 0/3] net: fix resource release in three old drivers
Date: Tue, 01 Dec 2026 23:12:59 +0400
Message-Id: <20261201-s2p-net2-v1-0-53345764a1dc@mbzuai.ac.ae>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMwQqDMBAFf0Xe2UCyUFF/RTzYdNOuhyhZlULw3
 xvtcYZhMpSTsKKvMhIforLEAq6u4D9TfLORV2GQpcaRdUZpNZE3MlMTWvfobBuCR8nXxEG+92p
 AKTD+pe7Pmf12TXCeP4OwgrNxAAAA
X-Change-ID: 20261201-s2p-net2-a6f815908ffc
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Chris Zankel <chris@zankel.net>, 
 Dominik Brodowski <linux@dominikbrodowski.net>, 
 Po-Yu Chuang <ratbert.chuang@gmail.com>
Cc: netdev@vger.kernel.org, Max Filippov <jcmvbkbc@gmail.com>, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796152382; l=1382;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=ZdTtKWwhEdAxp3QZNQZzPl4Gj3XWzbhrFOJBn7Whgoc=;
 b=qucfhwkMS3b9TbWvgWM87Wn08scuD3rhTYiSMQaXZ2PrsiFBA55ii1TF+Stw00nw8KYv82Dty
 YulJ4sQExBYAG5AH3ZvDYp951EMnwODDXx1wX2UVlNyz/+TSFsUbf8l
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Three small fixes for resources that probe or remove do not release
correctly: the register region of xtsonic, the net device of
xirc2ps_cs when its config fails, and the memory region of ftmac100.

I found these with spec2patch. I model-checked the probe and remove
paths of each driver with CBMC against formal specifications of the
kernel APIs they call. The specifications are checked against the kernel
source, and some of them are proved in Rocq against a transcription of
the kernel code. I also checked lock usage separately. With the help of
an AI coding assistant (Claude); I reviewed the analysis and the fix.
None of these was hit at runtime; all three were found statically.
Compile-tested only, not tested on hardware.

---
Arina Kharlamova (3):
      net: natsemi: xtsonic: fix release of the register memory region
      xirc2ps_cs: free the net device when xirc2ps_config() fails
      net: ftmac100: release the memory region with release_mem_region()

 drivers/net/ethernet/faraday/ftmac100.c  | 4 ++--
 drivers/net/ethernet/natsemi/xtsonic.c   | 9 +++++----
 drivers/net/ethernet/xircom/xirc2ps_cs.c | 7 ++++++-
 3 files changed, 13 insertions(+), 7 deletions(-)
---
base-commit: c712df600d056cc35ef7621e43c8e12513bae886
change-id: 20261201-s2p-net2-a6f815908ffc

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

