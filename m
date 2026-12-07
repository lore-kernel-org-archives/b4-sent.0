From: Weidong Wang <weidongw@illinois.edu>
Subject: [PATCH v2 0/2] iio: pressure: hp206c: Drop the unofficial ACPI ID
 and use a fixed name
Date: Mon, 07 Dec 2026 15:15:48 -0600
Message-Id: <20261207-kbug-l2432-v2-0-bc28f39879f9@illinois.edu>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAQiF2sC/22NwQ6CMBAFf4Xs2Zq2YBFO/ofhQGGBVVJMSxsN4
 d9t8epxknnzNnBoCR3U2QYWAzlaTAR5yqCbWjMioz4ySC6VkFyxp/Yjm2WRS1ZWbT7oig/FpYU
 4eFkc6H3E7s2PndcP7NZUSMZEbl3s53gLInl/w0EwwXhsFyXXWl3LG80zmYXcGXsPzb7vX5K+r
 n+5AAAA
X-Change-ID: 20261206-kbug-l2432-79a3fb90f45a
To: Jonathan Cameron <jic23@kernel.org>
Cc: David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Joshua Crofts <crofts@kernel.org>, 
 Leonard Crestez <cdleonard@gmail.com>, linux-iio@vger.kernel.org, 
 Andy Shevchenko <andriy.shevchenko@intel.com>, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796678148; l=1293;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=XdWpZPBSQxFSGPDwPF82Cif7zGxc0LxY9sZfArtKazQ=;
 b=twKhVd1h66KM/PMg2+E1t1JxoHKnKhmkDRkAUTH9VRDba33wkfEUyrpSjFGUo/dOiN663c1fz
 EC/I0VrW6CTDTVIqgkiYogxiJCL45zoVC423uEtnk1+NzI6Gtsy52Y+
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Andy pointed out that the ACPI ID HOP206C is not official and that no
device uses it. Patch 1 drops it, which also removes the ACPI path to
the NULL dereference that v1 fixed. Patch 2 is the v1 change, now a
cleanup with a rewritten commit message.

Changes in v2:
- New patch 1 drops the ACPI ID, as suggested by Andy.
- Patch 2: rewrote the commit message and dropped the Fixes tag (Andy).
  Kept Joshua's Reviewed-by, as the code is unchanged.
- Rebased from fixes-togreg onto togreg.
- v1: https://lore.kernel.org/all/20261206-kbug-l2432-v1-1-03fb470bb687@illinois.edu/

The patches and the changelogs were drafted with AI assistance (Claude
Code), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/iio/pressure/hp206c.o after each patch; no new warnings.
- checkpatch.pl --strict: no errors or warnings.

---
Weidong Wang (2):
      iio: pressure: hp206c: Drop the unofficial ACPI ID
      iio: pressure: hp206c: Use a fixed name for the IIO device

 drivers/iio/pressure/hp206c.c | 10 +---------
 1 file changed, 1 insertion(+), 9 deletions(-)
---
base-commit: fba506008a5b548ad2708bc2765a039cb00a47ab
change-id: 20261206-kbug-l2432-79a3fb90f45a

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

