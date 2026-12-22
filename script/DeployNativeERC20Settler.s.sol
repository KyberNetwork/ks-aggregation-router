// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.0;

import 'ks-common-sc-script/script/Base.s.sol';
import 'src/NativeERC20Settler.sol';

contract DeployNativeERC20SettlerScript is BaseScript {
  string salt = '261204';

  /**
   * @dev Deploys NativeERC20Settler to specified chains
   *
   * Usage:
   * Deploy to multiple chains using chain ids
   * forge script DeployNativeERC20SettlerScript \
   *   --sig "run(string[])" \
   *   "[1,137,8453]" \
   *   --account <account> \
   *   --broadcast
   */
  function run(string[] memory chainIds) public multiChain(chainIds) {
    if (bytes(salt).length == 0) {
      revert('salt is required');
    }
    string memory contractSalt = string.concat('NativeERC20Settler_', salt);

    (address settler,) = _createXDeploy(
      keccak256(abi.encodePacked(contractSalt)), type(NativeERC20Settler).creationCode
    );
    _writeAddress('native-erc20-settler', settler);
  }
}
