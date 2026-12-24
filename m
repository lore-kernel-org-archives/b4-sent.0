From: Daejun Park <daejun7.park@samsung.com>
Subject: [PATCH 0/2] xfs: fix log recovery of exchanges that set the file
 sizes
Date: Thu, 24 Dec 2026 21:11:03 +0900
Message-Id: <20261224-xfs-exchmaps-recovery-sizes-v1-0-6a888d5dd4c2@samsung.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIANcLLWsC/x3MQQqDQAwF0KtI1g04QUR6FXExjt+aRVUSkKni3
 R26fJt3kcMUTu/qIsOhrttaEF4VpSWuH7BOxSS1tEGk4Tw7I6flG3dnQ9oO2I9dTzi3MsYm1mP
 oukRl2A2z5v/eD/f9AFJC7eltAAAA
To: Carlos Maiolino <cem@kernel.org>
Cc: linux-xfs@vger.kernel.org, Dave Chinner <dgc@kernel.org>, 
 "Darrick J. Wong" <djwong@kernel.org>, Kyuwon Cho <kyuwon.cho@skku.edu>, 
 pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798114263; l=1180;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=iaW9O3i9vj8QL9vfkdaye+OQUXpUtR5sreIZ/ZSEtb0=;
 b=wQe9mm0KGP27uKP1JNtUZNLQKlnN4Ws72WgmjRis3yuUoiXFtqT43g7gk7zd3GWqNrXvpGtbX
 9whfMXdN1CMCGTChKnwx8R+a4huvGyWFnyQSQLs48Qg2AzZjRE3xH8R
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If the system crashes during an exchange that sets the file sizes, the
next mount can fail, or it can lose data of the file that grows.

The failing mount is a regression in the v7.5 merge window. Patch 2
fixes it, but without patch 1 that mount would then lose data. So both
patches need to go into v7.5, in this order. I will send an fstest that
covers both.

Recovery still refuses an intent that has only post-op work left. That
bug is older and needs a separate patch.

---
To: Carlos Maiolino <cem@kernel.org>
Cc: linux-xfs@vger.kernel.org
Cc: Dave Chinner <dgc@kernel.org>
Cc: Darrick J. Wong <djwong@kernel.org>
Cc: Kyuwon Cho <kyuwon.cho@skku.edu>
Cc: pdaejun@gmail.com

---
Daejun Park (2):
      xfs: set the incore file sizes when recovering a mapping exchange
      xfs: accept exchange intents that start beyond the new EOF

 fs/xfs/xfs_exchmaps_item.c | 60 ++++++++++++++++++++++++++++++++++++++--------
 1 file changed, 50 insertions(+), 10 deletions(-)
---
base-commit: 22d6f14a698a1c2d5cc96be523c466e928016272
change-id: 20261224-xfs-exchmaps-recovery-sizes-62ba4a0b188c

Best regards,
-- 
Daejun Park <daejun7.park@samsung.com>

