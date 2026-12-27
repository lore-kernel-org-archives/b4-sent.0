From: Sanju Sabu <sanjusabu@proton.me>
Subject: [PATCH 0/2] wifi: rtlwifi: btcoex: small cleanups
Date: Sun, 27 Dec 2026 14:41:16 +0530
Message-Id: <20261227-rtlwifi-cleanup-2-v1-0-29a4763e4ecd@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMywqDQAxA0V+RrBswER/0V6QLjVEjMpUZHwXx3
 zu1y7O494Sg3jTAMznB627B3i6CHgnI2LhB0bpo4JQLYi7Rr/NhvaHM2rhtQUaSLBeqUlLOIHa
 L194+97N+/R22dlJZfyO4ri+V1YrvdQAAAA==
X-Change-ID: 20261227-rtlwifi-cleanup-2-1c35c1801e23
To: Ping-Ke Shih <pkshih@realtek.com>
Cc: linux-wireless@vger.kernel.org, Sanju Sabu <sanjusabu@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798362874; l=720;
 i=sanjusabu@proton.me; s=20261227; h=from:subject:message-id;
 bh=n5Xl1B+3hUpu1feqa57CaxMcLnct2DXpGtjbcf6b+ys=;
 b=wOD50e86eRfiRcYbojIEc4Ag/Lx7eIqPpIUoNeCK3yMTXxm6w7E/WT1OS1Hvv2kkrwoOuylel
 gh0lX9nP23QAhbMg2GQ280zJzpwY/pjKPDuqqWXe26mYJQI+JO+o19Y
X-Developer-Key: i=sanjusabu@proton.me; a=ed25519;
 pk=lR2xornkxiR2/9RtB4kNKtBavW2pFguT+kNRkWjADec=
X-Endpoint-Received: by B4 Relay for sanjusabu@proton.me/20261227 with auth_id=2006
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Remove and merge duplicate branches in the Bluetooth coexistence code.

No functional change intended. Not tested on hardware.

Signed-off-by: Sanju Sabu <sanjusabu@proton.me>
---
Sanju Sabu (2):
      wifi: rtlwifi: btcoex: remove redundant max_interval branches
      wifi: rtlwifi: btcoex: merge identical cur_ps_tdma branches

 .../realtek/rtlwifi/btcoexist/halbtc8723b2ant.c      | 20 --------------------
 .../realtek/rtlwifi/btcoexist/halbtc8821a2ant.c      | 16 +++-------------
 2 files changed, 3 insertions(+), 33 deletions(-)
---
base-commit: 73726e7bf8e67ff0c71e4034a23d16afb6412304
change-id: 20261227-rtlwifi-cleanup-2-1c35c1801e23

Best regards,
--  
Sanju Sabu <sanjusabu@proton.me>

