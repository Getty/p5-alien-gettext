requires 'Alien::Base', '0.038';
requires 'parent';

on 'configure' => sub {
  requires 'Alien::Build', '1.00';
  requires 'Alien::Build::MM', '1.00';
  requires 'Capture::Tiny';
  requires 'ExtUtils::MakeMaker', '6.52';
  requires 'Path::Tiny';
};

on 'build' => sub {
  requires 'Alien::Build', '1.00';
  requires 'Capture::Tiny';
  requires 'Path::Tiny';
};

on 'test' => sub {
  requires 'Capture::Tiny';
  requires 'Path::Tiny';
  requires 'Test::Alien';
  requires 'Test::Alien::Build';
  requires 'Test::More', '0.96';
};
