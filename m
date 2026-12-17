From: Simon Meng <ghoker51@protonmail.com>
Subject: [PATCH 0/2] mtd: rawnand: meson: fix NAND identification after
 reset
Date: Thu, 17 Dec 2026 20:19:39 +0800
Message-Id: <20261217-b4-meson-nand-reset-v1-0-7b14549199e5@protonmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CQAxG4auQrm3iFAHjVQwLhvnVmljMFA0J4
 e6OuvwW763kyAqnU7VSxltdJysIu4rG22BXsKZikr20QULH8cAP+GRsgyXOcMzcRUlybEJbN6B
 SPjMuuvyu5/5vf8U7xvm7om37AJ6yPUt3AAAA
X-Change-ID: 20261217-b4-meson-nand-reset-7b2d2851635e
To: u-boot@lists.u-boot-project.org
Cc: Dario Binacchi <dario.binacchi@amarulasolutions.com>, 
 Michael Trimarchi <michael@amarulasolutions.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Arseniy Krasnov <avkrasnov@salutedevices.com>, u-boot-amlogic@groups.io, 
 Simon Meng <ghoker51@protonmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1320;
 i=ghoker51@protonmail.com; s=lx06-pgp; h=from:subject:message-id;
 bh=SnAeOYp/XQigKB0lcIkTupMzsP+utznG2rYIOuQpL3M=;
 b=owEBiQJ2/ZANAwAIAbb8b0UVDum0AcsmYgBrI9NcS6XKlHHDeKtOFwuPZOH5b8XZckLpDH2+Y
 Jqji8aWlT6JAk8EAAEIADkWIQQqIafb7oLS167ZbQ62/G9FFQ7ptAUCayPTXBsUgAAAAAAEAA5t
 YW51MiwyLjUrMS4xMiwyLDIACgkQtvxvRRUO6bQr0w//Z/EgEXXF0C/6/Q6hLHHlNLDEPzXrP56
 eFfElQu1M/psYPevbOdlhcV5YHoNQIzkyihQRmpAQFeBmRt3h9WREjQIn1HG6iL7L3Z2HEYgCmu
 6RyZU6RMfs4F+cNZoz8lCRz+1DxULh6AmhheqobXoiwYzuJt7GYKs4igDF+TICnPkfubcWkqHUO
 CI7U8QhNjz8jPBubeK66OO9J1a4RfyxP0dY/FGk8EW9cZ+h7aMWzxB41SsPVZOwxlol92yazlz4
 olxOW5OyY+nc95dAlmA3wUbXn9NpljOBeYmuIJncu6mZTbRLQ/bySAtJrKYI9FINj3DeOPYjEui
 qFj0iXCFiv0TwXLLcs2gzP57SRTiC/e1wEbssjfQd9hHErMGfQYcP9zHbeCV3MJgE/a+Y6BFN/V
 629rsN+IgNHlWUdceOyIq374OlKtdOKrWxqYIuinc5AZxnwoHGJ9xgwlFfnn+WLJd2DTifP101r
 6pi3rZ9kb7IMBkfvc5ri3DbZwRzWjN18HgrgMqhCcKQOW63zXdV0cB6uQt/E4VgW3v8j8XbT64a
 W9sasNB5Vsa+2CI0D7Vngjp61AjpqUxMlqKHzXe+J0ifqaWlSdcZeXCodXODOl224WndCIscbN2
 Q+HldZpFUgRhg8HvIuzST3sbiYatkD1KmUgpS3UVseAQBAU+hq7g=
X-Developer-Key: i=ghoker51@protonmail.com; a=openpgp;
 fpr=2A21A7DBEE82D2D7AED96D0EB6FC6F45150EE9B4
X-Endpoint-Received: by B4 Relay for ghoker51@protonmail.com/lx06-pgp with auth_id=1910
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

NAND detection on a Xiaomi LX06 (Amlogic AXG) intermittently fails
with -ENODEV. The Meson driver can issue READID while the chip is
still resetting. During one boot, 1000 consecutive RESET/READID pairs
all returned 00 ff. With a downstream wait after RESET, all 1000
returned the expected ID.

Patch 1 fixes the status polling result so nand_wait_ready() can retry
when the chip is still busy. Patch 2 waits after RESET, reusing the
existing pipeline drain and bounded FIFO wait helpers.

I built the series with s400_defconfig and Meson NAND enabled. I also
exercised the compiled driver under AArch64 emulation with simulated
status reads, including a chip becoming ready on the last poll and a
chip staying busy past the polling limit. The board results above are
from the downstream version.

Signed-off-by: Simon Meng <ghoker51@protonmail.com>
---
Simon Meng (2):
      mtd: rawnand: meson: report busy when status polling times out
      mtd: rawnand: meson: wait for NAND reset to complete before READID

 drivers/mtd/nand/raw/meson_nand.c | 17 +++++++++++++++--
 1 file changed, 15 insertions(+), 2 deletions(-)
---
base-commit: 05ef32987d314efbc811b99c6bf53815cf192727
change-id: 20261217-b4-meson-nand-reset-7b2d2851635e

Best regards,
--  
Simon Meng <ghoker51@protonmail.com>

