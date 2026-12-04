# User manual

The [README](../../README.md) describes what the amp-devcontainer images contain and how to use the images.
This manual describes how to set up and use the features that the images support, one page per feature.
It is for developers and CI maintainers that use an amp-devcontainer flavor and want to know which tool to choose, how to configure it and what its limits are.

## How the pages are organized

Every page answers the same questions:

- why you would use the feature and who it is for;
- which flavors and toolchains support it;
- the minimal configuration, and the commands to run it;
- what the feature can not do, so you don't find out the hard way.

The commands and options on the pages are the ones that the [integration tests](../../test) run against the images, using the [test workspace](../../test/cpp/workspace).
A page says when a combination is only built and not run in the container, for instance because the result is a Windows executable.
The tests in [test/repository](../../test/repository) check that the options on a page are the ones that the test workspace uses.

> [!NOTE]
> The pages assume that you use the [amp-devcontainer-cpp](../../README.md#amp-devcontainer-cpp) flavor, or a flavor that is built on top of it.

## Pages

- [Code coverage](./coverage.md); measure line, branch, decision and condition (MC/DC) coverage with GCC or Clang, and what is possible when cross-compiling for Windows.

The following pages are planned.
They are listed so that you can tell us which ones you need first.

- Static analysis and formatting (clang-tidy, include-what-you-use, clang-format)
- Sanitizers and fuzzing
- Cross-compiling for Windows with clang-cl
- Package management (CPM.cmake and Conan)
- Mutation testing; it is temporarily disabled, see the README

## Contributing to the manual

Add or change a page in the same pull request as the feature or the test that it describes.
Take commands from the test workspace instead of writing them from memory, and add the check to `test/repository` that keeps them in sync.
See [the contribution guidelines](../../.github/CONTRIBUTING.md) for the conventions that apply to the repository.
