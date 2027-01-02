From: Artur Serhieiev <as211303@gmail.com>
Subject: [PATCH 7.4.y 00/10] exfat: fix data loss in mmap, buffered and
 direct writes
Date: Sat, 02 Jan 2027 15:26:58 +0000
Message-Id: <20270102-exfat-data-loss-7-4-y-v1-0-baf50db3c0d7@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQ6CMBAAv0L27JK2NFb8ivGwwgJrCJBuNRDC3
 616nElmdlCOwgrXYofIb1GZpwz2VEAz0NQzSpsZnHHBWOOQ144StpQIx1kVA3rcsK5dqC7Wnj1
 VkNslcifr73uDUPpyg/tf6+vx5CZ9n3AcHwyl7l2AAAAA
X-Change-ID: 20270102-exfat-data-loss-7-4-y-9927381164a3
To: stable@vger.kernel.org, Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Sasha Levin <sashal@kernel.org>, Namjae Jeon <linkinjeon@kernel.org>
Cc: Chi Zhiling <chizhiling@kylinos.cn>, 
 Youling Tang <tangyouling@kylinos.cn>, 
 Sungjong Seo <sj1557.seo@samsung.com>, Yuezhang Mo <yuezhang.mo@sony.com>, 
 Christian Brauner <brauner@kernel.org>, 
 "Darrick J. Wong" <djwong@kernel.org>, exfat@lists.linux.dev, 
 linux-fsdevel@vger.kernel.org, linux-xfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Artur Serhieiev <as211303@gmail.com>, 
 Christoph Hellwig <hch@lst.de>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798903838; l=5545;
 i=as211303@gmail.com; s=20261221; h=from:subject:message-id;
 bh=ZotwWPfr5X9D23e8SbRegerHwMvuDqdL+NqZeYFjDQg=;
 b=PYXZlqSoFhckaE15mvD1kEd9WyIuoFRmZOqTL7dV8LTT5GOGZZ14xhSTUgUAKv5313mDLJzhW
 IoL5LCXndwZAmE5Zvkvm+y+JZoxsixONPiXRbczaUOP15i6URLvMbea
X-Developer-Key: i=as211303@gmail.com; a=ed25519;
 pk=oseO+TYUSXnekPutnatxoBBHJQJtL3v6MiPDrEoNTVc=
X-Endpoint-Received: by B4 Relay for as211303@gmail.com/20261221 with auth_id=1955
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hello,

exFAT loses data in 7.3.y and 7.4.y. This series brings the fixes from
mainline to 7.4.y. The 7.3.y version follows as a separate series.

The easiest case to hit: one thread stores through a shared mapping
while another thread reads the same file. The reader holds the inode
lock, so inode_trylock() in exfat_page_mkwrite() fails and the function
returns VM_FAULT_RETRY. do_page_mkwrite() does not treat this as an
error. The page becomes writable, but valid_size is not extended, and
the data is read back as zeroes later. msync() and fsync() return 0 and
nothing is logged.

Buffered and direct writes have similar races with reads and page
faults. Also, when write() stops early because the source buffer
faults, valid data in the same block is zeroed. The series fixes these
too.

The program at the end stores one byte in each of 1536 pages while
another thread reads the file. Pages lost in three runs, QEMU, 4 CPUs:

  7.4                      227, 433, 186
  7.4 with this series       0,   0,   0

6.18.71 loses nothing in this test.

I also ran 32 tests: mmap, buffered, direct and AIO writes, truncate,
fallocate, ENOSPC, swap files, shutdown, remount after an error and
random mixes of these, with 4K, 32K and 128K clusters, and again with
KASAN and lockdep. On 7.4 without the series 14 of them fail. With the
series all pass.

All ten patches apply to 7.4 unchanged, and fs/iomap and fs/exfat build
after each one. Patches 1, 2, 5 and 6 have a stable tag. The others do
not, but only patch 10 stops the loss above, and it builds on the ones
before it. Patches 2, 7, 8 and 10 are over the 100 line limit.

Namjae, Chi, are you OK with these patches in 7.4.y and 7.3.y?

I used an AI assistant (Claude Code) to find the commits, to write the
tests and to draft this letter. The numbers are from real runs.

== fxloss.c ==

  /* exFAT: stores made through a shared mapping are lost
   * while another thread reads the file.
   * cc -O2 -pthread fxloss.c -o fxloss && ./fxloss /mnt/exfat/file
   * Exit status 0: every byte is there, 1: data lost.
   */
  #define _GNU_SOURCE
  #include <fcntl.h>
  #include <pthread.h>
  #include <stdio.h>
  #include <stdlib.h>
  #include <sys/mman.h>
  #include <unistd.h>

  #define PAGE 4096UL
  #define PAGES 1536UL
  #define WRITERS 4UL

  static unsigned char *map;
  static int fd;
  static volatile int stop;

  static void *writer(void *arg)
  {
      for (unsigned long i = (unsigned long)arg; i < PAGES; i += WRITERS)
          map[i * PAGE] = 1;
      return NULL;
  }

  static void *reader(void *arg)
  {
      static char buf[256 * 1024];
      unsigned int seed = 5;

      while (!stop)
          if (pread(fd, buf, sizeof(buf),
                rand_r(&seed) % (PAGES * PAGE)) < 0)
              break;
      return arg;
  }

  int main(int argc, char **argv)
  {
      pthread_t w[WRITERS], r;
      unsigned long lost = 0;
      unsigned char b;

      if (argc != 2)
          return 2;
      fd = open(argv[1], O_RDWR | O_CREAT | O_TRUNC, 0644);
      if (fd < 0 || ftruncate(fd, PAGES * PAGE)) {
          perror(argv[1]);
          return 2;
      }
      map = mmap(NULL, PAGES * PAGE, PROT_READ | PROT_WRITE,
             MAP_SHARED, fd, 0);
      if (map == MAP_FAILED) {
          perror("mmap");
          return 2;
      }
      pthread_create(&r, NULL, reader, NULL);
      for (unsigned long i = 0; i < WRITERS; i++)
          pthread_create(&w[i], NULL, writer, (void *)i);
      for (unsigned long i = 0; i < WRITERS; i++)
          pthread_join(w[i], NULL);
      stop = 1;
      pthread_join(r, NULL);
      if (msync(map, PAGES * PAGE, MS_SYNC) ||
          munmap(map, PAGES * PAGE) || fsync(fd)) {
          perror("sync");
          return 2;
      }
      posix_fadvise(fd, 0, 0, POSIX_FADV_DONTNEED);
      for (unsigned long i = 0; i < PAGES; i++)
          if (pread(fd, &b, 1, i * PAGE) != 1 || b != 1)
              lost++;
      printf("%lu of %lu pages lost\n", lost, PAGES);
      return lost != 0;
  }

---
Chi Zhiling (4):
      iomap: export iomap_bio_read_folio_range_sync()
      exfat: drain dirty pages after forced shutdown
      exfat: increase VDL before unlocking initialized folios
      exfat: zero invalid VDL tails in buffered and direct reads

Christian Brauner (2):
      exfat: keep the current mount options on remount
      exfat: don't set SB_RDONLY after filesystem errors

Namjae Jeon (2):
      exfat: serialize file expansion with mmap write faults
      exfat: coordinate direct writes with mmap faults

Youling Tang (2):
      exfat: fix iomap mapping when writeback races with truncate
      exfat: don't map EXFAT_EOF_CLUSTER as a physical cluster

 fs/exfat/exfat_fs.h   |  21 ++-
 fs/exfat/fatent.c     |   6 +-
 fs/exfat/file.c       | 481 ++++++++++++++++++++++++++++++++++++++------------
 fs/exfat/inode.c      |  43 +++--
 fs/exfat/iomap.c      | 395 ++++++++++++++++++++++++++++-------------
 fs/exfat/iomap.h      |  10 +-
 fs/exfat/misc.c       |  20 ++-
 fs/exfat/namei.c      |  27 +--
 fs/exfat/super.c      |  41 +++--
 fs/iomap/bio.c        |   1 +
 fs/iomap/internal.h   |  12 --
 include/linux/iomap.h |   9 +
 12 files changed, 757 insertions(+), 309 deletions(-)
---
base-commit: 87b69755cfd30f028f8f8822a7f1ea88036f7d88
change-id: 20270102-exfat-data-loss-7-4-y-9927381164a3

Best regards,
--  
Artur Serhieiev <as211303@gmail.com>

