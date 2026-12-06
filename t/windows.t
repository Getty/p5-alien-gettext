#!/usr/bin/env perl
use strict;
use warnings;
use Test::More;
use File::Temp ();
use File::Spec ();
use Cwd ();

# Native Windows (MSWin32) is not supported for now: Makefile.PL must say
# "OS unsupported", write no Makefile and exit 0, so that CPAN testers grade NA.
# The guard is the header of [MakeMaker::Awesome] in dist.ini; it is run here
# with $^O faked, and again inside the generated Makefile.PL when the tests run
# from a built dist (dzil test).

my $guard = do {
  open my $fh, '<', 'dist.ini' or die "dist.ini: $!";
  join '', map { /^header\s*=\s?(.*)$/ ? "$1\n" : () } <$fh>;
};
ok( length $guard, 'dist.ini carries a Makefile.PL header' );
like( $guard, qr/MSWin32/, 'the header names MSWin32' );
unlike( $guard, qr/cygwin|msys/i, 'cygwin and msys are left alone' );

my $perl = $^X;
my $cwd0 = Cwd::getcwd();

# Run $code (perl source) in a fresh directory; returns ( output, exit, files ).
sub run_in_tmp {
  my ( $code ) = @_;
  my $dir = File::Temp::tempdir( CLEANUP => 1 );
  my $src = File::Spec->catfile( $dir, 'run.pl' );
  open my $fh, '>', $src or die "$src: $!";
  print {$fh} $code;
  close $fh;
  chdir $dir or die "$dir: $!";
  my $out = qx{"$perl" run.pl 2>&1};
  my $rc  = $? >> 8;
  opendir my $dh, '.' or die $!;
  my @files = sort grep { !/^\.\.?$/ && $_ ne 'run.pl' } readdir $dh;
  closedir $dh;
  chdir $cwd0 or die "$cwd0: $!";
  return ( $out, $rc, \@files );
}

{
  my ( $out, $rc, $files ) = run_in_tmp(
    "BEGIN { \$^O = 'MSWin32' }\n$guard\nprint \"reached\\n\";\n" );
  like( $out, qr/OS unsupported/, 'header on MSWin32 says OS unsupported' );
  unlike( $out, qr/reached/, 'header on MSWin32 stops before the rest of the Makefile.PL' );
  is( $rc, 0, 'header on MSWin32 exits 0' );
  is_deeply( $files, [], 'header on MSWin32 writes no file' );
}

{
  my ( $out ) = run_in_tmp(
    "BEGIN { \$^O = 'linux' }\n$guard\nprint \"reached\\n\";\n" );
  unlike( $out, qr/OS unsupported/, 'header on linux stays quiet' );
  like( $out, qr/reached/, 'header on linux lets the Makefile.PL go on' );
}

SKIP: {
  skip 'no generated Makefile.PL here (run through dzil test to cover it)', 5
    unless -f 'Makefile.PL';
  my $mkpl = Cwd::abs_path( 'Makefile.PL' );
  # The installer has already run Makefile.PL here, so a Makefile may exist:
  # the faked run must leave it exactly as it was (not written, not touched).
  my $before = -e 'Makefile' ? ( stat 'Makefile' )[9] : undef;
  my ( $out, $rc, $files ) = run_in_tmp(
    "BEGIN { \$^O = 'MSWin32' }\ndo q{$mkpl}; print \"reached\\n\";\n" );
  like( $out, qr/OS unsupported/, 'Makefile.PL on MSWin32 says OS unsupported' );
  unlike( $out, qr/reached/, 'Makefile.PL on MSWin32 ends before writing a Makefile' );
  is( $rc, 0, 'Makefile.PL on MSWin32 exits 0' );
  is_deeply( $files, [], 'Makefile.PL on MSWin32 writes no file in its working directory' );
  my $after = -e 'Makefile' ? ( stat 'Makefile' )[9] : undef;
  is( $after, $before, 'Makefile.PL on MSWin32 wrote no Makefile in the dist' );
}

done_testing;
