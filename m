From: Radu Sabau <radu.sabau@analog.com>
Subject: [PATCH v3 0/6] iio: imu: adis: Use a kfifo buffer for the devices
 with a FIFO
Date: Wed, 16 Dec 2026 13:07:59 +0200
Message-Id: <20261216-adis-fifo-v3-0-10f8af60e9f0@analog.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAA9xImsC/22QzW7DIBCEX8XiXFfLYrA3p75H1cMCS0LV2Klxr
 FZR3r04kfoj9ThivmFmL6rInKWoXXNRs6y55Gmswjw0Khx43EubY9UKAZ3WaFqOubQpp6lFYvI
 dmWS8VdV/miXlj1vW88tdl7N/lbBsAZvjkMsyzZ+3z1a9+f7LXXULbXIcSWq6aHrikd+m/WOYj
 moLXvEHRRh+o1jR3nWaHZK1Jv5Br/dSs7yf687l3lSdeAmHunLXUKdJA3BABJtw6Cz4nmwCHxn
 YeJ96b7Sk29hvykvtIMS1TghxIEOB0bEDSdEP9To9JT8k3ijPRdra5ZiXXYPCIfQ29tCBHYBtB
 2QxUawPIg6SF+iRdS1+/QJUz6LoqAEAAA==
X-Change-ID: 20261123-adis-fifo-29a9b493f3b5
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Radu Sabau <radu.sabau@analog.com>
Cc: linux-iio@vger.kernel.org, linux@analog.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797419282; l=4707;
 i=radu.sabau@analog.com; s=20261001; h=from:subject:message-id;
 bh=rgvVjHhAjmHAV2l1saErHGMi/VI/WmvTgyiP3+A22t0=;
 b=XFeaTncoG2EfmP1kXGqa1Xv9nEcm+iNbfVcc1aMw4gAStJ8FVRCDu4sFg3pT9zKrPHtE8Xoar
 gLJiXeNxsC+A64h8BPWy5CluE2jc2+phlHfM5+GtzEOY7QsN+DsMzDP
X-Developer-Key: i=radu.sabau@analog.com; a=ed25519;
 pk=XOZSO/Ut8qfYw7khL8lUF65Pgl+VLihISyS+Iy9jY8c=
X-Endpoint-Received: by B4 Relay for radu.sabau@analog.com/20261001 with auth_id=1094
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series follows the ADIS16607 driver, which was applied without its
buffered capture so that the adislib part could be done first, as
suggested in the review of that series.

The devices with a hardware FIFO (has_fifo, the ADIS1657x variants of the
adis16475 driver so far) capture through the triggered buffer. Their FIFO
interrupt is requested with iio_trigger_generic_data_rdy_poll() as the
threaded handler, which calls iio_trigger_poll() from the IRQ thread, even
though that helper is meant for hard interrupt context, and the capture then
depends on whatever trigger is selected.

The series applies on top of two patches that are already in the testing
branch of iio.git: "iio: imu: adis16475: Use the reset timeouts of the
ADIS1657x" and "iio: imu: adis: Clear pointers after freeing in
adis_update_scan_mode()", see prerequisite-patch-id.

Patch 1 adds a helper to adislib that sets up a kfifo buffer and requests
the FIFO interrupt as a oneshot threaded IRQ running a handler supplied by
the driver. The interrupt is requested disabled and the driver enables and
disables it from its buffer setup functions. It is masked on the host
because the devices using the helper cannot mask it themselves
(unmasked_drdy).

Patches 2 and 3 convert the adis16475 FIFO variants. The
trigger/current_trigger attribute of these devices is kept, so there is no
change in the interface, but the buffer does not use the trigger any more:
writing it is accepted and has no effect, and a buffer can now also be
enabled without selecting one. The driver registers that trigger itself,
only for the variants that already had it.

Patch 4 removes the FIFO handling from the data ready trigger, which no
device uses any more.

Patches 5 and 6 add the buffered capture to the adis16607 on top of the
helper, and the reporting of loss of external sync, which was left out of
the base series as it is reported from the FIFO interrupt handler.

The adis16607 works without the interrupt as it did before this series:
without one no buffer is set up and it keeps doing direct reads. When there
is one, its type is taken from firmware.

This was tested on a Raspberry Pi 4 with an ADIS16607 and an ADIS16577-2
wired over SPI.

Link to the ADIS16607 series: https://lore.kernel.org/r/20261118-adis16607-v7-0-707609737691@analog.com

---
Changes in v3:
- Patch 1: use "Return:" in the kernel-doc, comment the interrupt flags
  and drop a sentence from the commit message.
- Patch 3: the legacy trigger can only be selected on its own device.
  ADIS16475 now selects IIO_BUFFER and IIO_ADIS_LIB_BUFFER unconditionally,
  which fixes a build failure with IIO_BUFFER=n.
- Patch 5: use a separate constant buffer to send the FIFO pop command.
  Clear the latched DIAG_STAT flags before the interrupt is enabled and
  call enable_irq() without the adis lock. Take the timestamp together
  with the FIFO count. Annotate the watermark accesses with
  READ_ONCE()/WRITE_ONCE(). Log a rate limited error when an SPI access
  fails. Shorter commit message.
- Patch 6: return IRQ_NONE again when the FIFO threshold is not met, so
  the spurious interrupt detection still applies.
- Link to v2: https://patch.msgid.link/20261208-adis-fifo-v2-0-7641a629553d@analog.com

To: Jonathan Cameron <jic23@kernel.org>
To: David Lechner <dlechner@baylibre.com>
To: Nuno Sá <nuno.sa@analog.com>
To: Andy Shevchenko <andy@kernel.org>
To: Michael Hennerich <Michael.Hennerich@analog.com>
To: Radu Sabau <radu.sabau@analog.com>
Cc: linux-iio@vger.kernel.org
Cc: linux@analog.com

---
Radu Sabau (6):
      iio: imu: adis: Add a kfifo buffer setup helper for FIFO devices
      iio: imu: adis16475: Pass the device and timestamp to the sample helpers
      iio: imu: adis16475: Use a kfifo buffer for the devices with a FIFO
      iio: imu: adis: Drop the FIFO handling from the data ready trigger
      iio: imu: adis16607: Add FIFO-based buffered capture
      iio: imu: adis16607: Report loss of external sync

 drivers/iio/imu/Kconfig        |   6 +-
 drivers/iio/imu/adis16475.c    | 116 ++++++++---
 drivers/iio/imu/adis16607.c    | 425 +++++++++++++++++++++++++++++++++++++++--
 drivers/iio/imu/adis_buffer.c  |  51 +++++
 drivers/iio/imu/adis_trigger.c |  52 +++--
 include/linux/iio/imu/adis.h   |  24 +++
 6 files changed, 618 insertions(+), 56 deletions(-)
---
base-commit: 2eacc75d7040580a540952f9d2eaee60fbe072a1
change-id: 20261123-adis-fifo-29a9b493f3b5
prerequisite-patch-id: 9419100ac2205f28450b795f0bda0a3bbf7b31ef
prerequisite-patch-id: be208e9a202ccd8939ca26a60efdb83f379fb8fa

Best regards,
--  
Radu Sabau <radu.sabau@analog.com>

