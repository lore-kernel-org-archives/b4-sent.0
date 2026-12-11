From: Igor Velkov <iav@iav.lv>
Subject: [PATCH 0/6] cmd: lwip: wget: decompress gzip and zstd while
 downloading
Date: Fri, 11 Dec 2026 02:14:13 +0000
Message-Id: <20261211-b4-wget-unpack-v1-0-f1224fdfb171@iav.lv>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAHVcG2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0ND3SQT3fL01BLd0ryCxORsINci0cg0zcDYNMVACaipoCg1LbMCbGB
 0bG0tAN184IxgAAAA
To: Jerome Forissier <jerome.forissier@arm.com>, 
 Tom Rini <trini@konsulko.com>
Cc: Simon Glass <sjg@chromium.org>, 
 Heinrich Schuchardt <xypron.glpk@gmx.de>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Adriano Cordova <adrianox@gmail.com>, 
 James Hilliard <james.hilliard1@gmail.com>, u-boot@lists.u-boot-project.org, 
 Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=3513; i=iav@iav.lv;
 h=from:subject:message-id; bh=I3nNPk6pYW78Cpy7aZTye4RjdPVxu+dEiQQmpk3eKMM=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNnSMWUnWTyr1+yK4Z+v+FZDKvqN0Hbf4gDu1+wtQSsNk
 9/ZrTXuKGVhEONikBVTZJlwSONWxpKrf/09zB/AzGFlAhnCwMUpABP5eoOR4cTR8BMVqUeE5f3n
 tG7vTraxfxDw+9Jvwx21Ctwhi9Z+2cbIsPHDbc6++c4nP/1M3qzyzqp/d+C28MBvV1aK9+SunRm
 4lBcA
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

wget -o, now in next, writes a download to a block device as it arrives.
This series adds -d gz|zstd, which decompresses on the way, onto a
block device or into memory (-d none keeps the data as is), and
zstdwrite, the zstd counterpart of gzwrite. A compressed disk image can
then go from the server to the disk without staging the whole image in
RAM.

Patch 1 widens wget_info->file_size to u64. Patch 2 lets the stream sink
write to memory, with the output reserved in LMB as for any download.
Patches 3 and 4 add gzip and zstd decoding to the sink, behind
STREAM_SINK_GZIP and STREAM_SINK_ZSTD, both off by default. Patches 5
and 6 add wget -d and zstdwrite.

Tested on a Helios4 (Armada 388, 32-bit, 2 GiB RAM, 1 GbE, SATA HDD)
with a 600 MiB disk image; the size in brackets is that of the file
downloaded, times in seconds, CRC32 of the result as expected in every
case:

                               wget -d    wget -d -o    wget to RAM,
                               to RAM     to disk       then write
  none (600 MiB)                 7.5        18.8          29.7
  gzip -6 (175.6 MiB)           10.6        22.4          25.8
  zstd -3 (156.7 MiB)           15.3        27.2          27.6
  zstd -3 --long=29 (139.7 MiB) 14.6        26.5          26.8

For gzip, the middle column is

  wget -d gz -o scsi 0 -s 40000000 http://192.168.1.6/ub-test/w29.img.gz

and the last one the sum of

  wget 0x10000000 http://192.168.1.6/ub-test/w29.img.gz
  gzwrite scsi 0 0x10000000 ${filesize} 100000 40000000

with zstdwrite in place of gzwrite for zstd, and for none

  wget 0x10000000 http://192.168.1.6/ub-test/w29.img
  scsi write 0x10000000 0x200000 0x12c000

Also on the Helios4: wget -d gz and -d zstd twice to one address and
onto a partition at an offset, CRC32 as expected; output into U-Boot's
own memory refused.

Each commit builds for sandbox, sandbox64_lwip and qemu_arm (32-bit,
lwIP); ut lib lib_test_sink_{blk,mem,gzip,zstd} and ut cmd
cmd_test_zstdwrite pass.

The unit tests do not cover a zstd window from LMB, nor wget -d itself:
the HTTP responder of sandbox's lwIP tests (test/dm/lwip_ipv6.c) returns
a fixed 9-byte body, so it cannot serve a compressed file. The board
tests above cover both.

Signed-off-by: Igor Velkov <iav@iav.lv>
---
Igor Velkov (6):
      net: lwip: wget: keep the download size in 64 bits
      lib: stream_sink: write to memory
      lib: stream_sink: decompress gzip
      lib: stream_sink: decompress zstd
      cmd: lwip: wget: decompress while downloading
      cmd: add zstdwrite

 cmd/Kconfig                 |  16 +-
 cmd/Makefile                |   1 +
 cmd/lwip/wget.c             |  89 +++++++--
 cmd/zstdwrite.c             | 115 ++++++++++++
 configs/sandbox_defconfig   |   3 +-
 doc/usage/cmd/wget.rst      |  44 ++++-
 doc/usage/cmd/zstdwrite.rst |  77 ++++++++
 include/net-common.h        |   2 +-
 include/stream_sink.h       |  63 ++++++-
 lib/Kconfig                 |  25 ++-
 lib/stream_sink.c           | 443 +++++++++++++++++++++++++++++++++++++++++++-
 net/lwip/wget.c             |   2 +-
 test/cmd/Makefile           |   1 +
 test/cmd/zstdwrite.c        | 104 +++++++++++
 test/lib/stream_sink.c      | 341 +++++++++++++++++++++++++++++++++-
 15 files changed, 1284 insertions(+), 42 deletions(-)
---
base-commit: 1ee9117fd7025b47e53dbed378e7d583bc5710e8
change-id: 20261211-b4-wget-unpack-b48a25f035d0

Best regards,
-- 
Igor Velkov <iav@iav.lv>

