From: Maoyi Xie <maoyixie.tju@gmail.com>
Subject: [PATCH iwlwifi-next 0/4] wifi: iwlwifi: dvm: validate indices and
 lengths from the firmware
Date: Mon, 14 Dec 2026 14:44:21 +0800
Message-Id: <20261214-iwlwifi-dvm-fw-checks-v1-0-b84e12bb9750@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAEWQH2sC/22NzQrCMBCEX6Xs2YX8QAVfRTyk241Zf6IktSmUv
 ruJ4s3jzHwzs0LmJJzh0K2QeJYsj1iF3nVAwcUzo4xVg1Gm10ZblHIr4gXH+Y6+IAWma8a96pU
 1VntNCmr3mdjL8tk9wq8SeZng9E3za7gwTW268YPLjENykUKz/p80CLbtDdFIr7a0AAAA
X-Change-ID: 20261213-iwlwifi-dvm-fw-checks-70603231f1c0
To: Miri Korenblit <miriam.rachel.korenblit@intel.com>
Cc: Maoyi Xie <maoyixie.tju@gmail.com>, linux-wireless@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797230661; l=1174;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=elELH40KkaEQgHW90Zr0iA2FlTVXbPg1KBBHwVgHwhI=;
 b=j4LdwxvDHHNguzfVyIa8C9U6sDTkN/PT09hbrhsw0/RmUxpgnwlUdxbqOfGvdVyMsbJHAGoYh
 8A3NLY6mpXoCCZ8FqLPyOctbXGi5nXYL16rC9mGaz6gzxfDw6NO2NFQ
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These patches add or fix checks of a station ID, a TID, a NoA length,
an MPDU byte count and a TX frame count that the firmware reports to
iwldvm. The patches are independent.

Found with a CodeQL-based static analysis tool that we are developing.
Each out-of-range access was reproduced in a userspace harness under
sanitizers, which report nothing with the patches. Nothing was tested
on hardware. The patches were compile-tested with W=1 on iwlwifi-next.

I used an LLM to help write the harnesses and these patches.

---
Maoyi Xie (4):
      wifi: iwlwifi: dvm: validate sta_id and tid in BA notification
      wifi: iwlwifi: dvm: bound the NoA copy by the notification length
      wifi: iwlwifi: dvm: fix the RX MPDU length check
      wifi: iwlwifi: dvm: validate REPLY_TX response length

 drivers/net/wireless/intel/iwlwifi/dvm/rx.c |  9 ++++++++-
 drivers/net/wireless/intel/iwlwifi/dvm/tx.c | 20 ++++++++++++++++++--
 2 files changed, 26 insertions(+), 3 deletions(-)
---
base-commit: 23ef8a20c1cad293391813a415a19774ba29116d
change-id: 20261213-iwlwifi-dvm-fw-checks-70603231f1c0

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

