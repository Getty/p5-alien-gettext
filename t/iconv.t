#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;
use Test::Alien::Build;
use Capture::Tiny qw( capture_merged );
use Config;
use Path::Tiny qw( path tempdir );

# gettext-tools cannot be built without an iconv. Run the alienfile's share
# build steps against a fake gettext source tree: its ./configure records the
# options it is given and writes gettext-tools/config.h with or without
# HAVE_ICONV, as the real one does when it finds an iconv or not. That checks
# the OpenBSD handling without an OpenBSD box.

plan skip_all => 'the fake configure and make are /bin/sh scripts' if $^O eq 'MSWin32';
plan skip_all => 'perl builds with '.$Config{make}.', the fake stands in for make'
  unless $Config{make} eq 'make';

# The tools the alienfile's last build step expects (its @bins).
my @bins = qw(
  msgfmt msgfilter msgcmp msgcomm msgmerge xgettext
  msgexec msguniq msginit msgunfmt msgconv
);

# Run the share build hook for $os; $iconv says whether configure found one.
sub share_build {
  my ( %args ) = @_;

  my $bin = tempdir;
  my $calls = $bin->child('make.calls');
  my $make = $bin->child('make');
  $make->spew(qq{#!/bin/sh\n[ "\$1" = -f ] && exit 0\necho "make \$*" >> "$calls"\nexit 0\n});
  $make->chmod(0755);
  local $ENV{PATH} = "$bin:$ENV{PATH}";

  my $build = do { local $^O = $args{os}; alienfile filename => 'alienfile' };
  $calls->remove;    # the alienfile's own make probe at load time

  my $config_h = $args{iconv} ? '#define HAVE_ICONV 1' : '/* #undef HAVE_ICONV */';
  my $src = tempdir;
  my $configure = $src->child('configure');
  $configure->spew(<<"SH");
#!/bin/sh
for arg in "\$@"; do echo "\$arg"; done > configure.args
mkdir -p gettext-tools/src
echo '$config_h' > gettext-tools/config.h
for t in @bins; do
  echo '#!/bin/sh' > gettext-tools/src/\$t
  chmod 755 gettext-tools/src/\$t
done
SH
  $configure->chmod(0755);

  $build->install_prop->{prefix} = tempdir->stringify;
  my $cwd = path('.')->absolute;
  chdir $src or die "chdir $src: $!";
  my $error;
  my $log = capture_merged {
    eval { $build->meta->call_hook( build => $build ); 1 } or $error = $@;
  };
  chdir $cwd or die "chdir $cwd: $!";

  return {
    error     => $error,
    log       => $log,
    configure => [ $src->child('configure.args')->lines({ chomp => 1 }) ],
    make      => [ -e $calls ? $calls->lines({ chomp => 1 }) : () ],
  };
}

subtest 'OpenBSD: configure looks for libiconv under /usr/local' => sub {
  my $run = share_build( os => 'openbsd', iconv => 1 );
  is $run->{error}, undef, 'share build runs through';
  ok( ( grep { $_ eq '--with-libiconv-prefix=/usr/local' } @{ $run->{configure} } ),
    'configure gets --with-libiconv-prefix=/usr/local' );
  is_deeply $run->{make}, [ 'make ', 'make install' ], 'make and make install ran';
};

subtest 'other systems: configure searches for iconv on its own' => sub {
  my $run = share_build( os => 'linux', iconv => 1 );
  is $run->{error}, undef, 'share build runs through';
  ok( !( grep { /^--with-libiconv-prefix/ } @{ $run->{configure} } ),
    'no --with-libiconv-prefix' );
};

subtest 'no iconv found: stop after configure and say why' => sub {
  my $run = share_build( os => 'openbsd', iconv => 0 );
  like $run->{error}, qr/needs? an iconv.*libiconv/s, 'build stops naming the missing iconv';
  is_deeply $run->{make}, [], 'make never ran';
};

done_testing;
