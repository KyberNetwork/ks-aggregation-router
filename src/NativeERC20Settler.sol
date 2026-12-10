// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {INativeERC20Settler} from './interfaces/INativeERC20Settler.sol';
import {INativeERC20SettlerCallback} from './interfaces/INativeERC20SettlerCallback.sol';

import {ICommon} from 'ks-common-sc/src/interfaces/ICommon.sol';
import {CalldataDecoder} from 'ks-common-sc/src/libraries/calldata/CalldataDecoder.sol';
import {TokenHelper} from 'ks-common-sc/src/libraries/token/TokenHelper.sol';

import {IERC20} from 'openzeppelin-contracts/contracts/token/ERC20/IERC20.sol';

/// @title NativeERC20Settler
/// @notice Transfers the balance minus 1 wei of each given native or ERC20 token, held by itself or
/// pulled from a given address, to a recipient, or calls that address back to perform the
/// transfers, reverting if the recipient receives less than the minimum amount of any token
contract NativeERC20Settler is INativeERC20Settler, ICommon {
  using CalldataDecoder for bytes;
  using TokenHelper for address;

  receive() external payable {}

  /// @inheritdoc INativeERC20Settler
  function execute(bytes calldata ownerData, bytes calldata)
    external
    payable
    returns (bytes memory)
  {
    return _settle(ownerData);
  }

  /// @notice Settles the tokens described by `data`, in the layout of `ownerData` of {execute}
  function _settle(bytes calldata data) internal returns (bytes memory) {
    address[] calldata tokens = data.decodeAddressArray(0);
    uint256[] calldata minAmounts = data.decodeUint256Array(1);
    address from = data.decodeAddress(2);
    address to = data.decodeAddress(3);
    bytes calldata callbackData = data.decodeBytes(4);

    if (tokens.length != minAmounts.length) {
      revert MismatchedArrayLengths();
    }
    if (to == address(0)) {
      revert InvalidAddress();
    }

    uint256[] memory amounts = new uint256[](tokens.length);
    for (uint256 i = 0; i < tokens.length; i++) {
      amounts[i] = tokens[i].balanceOf(to);
    }

    if (callbackData.length != 0) {
      INativeERC20SettlerCallback(from).nativeERC20SettlerCallback(tokens, minAmounts, callbackData);
    } else {
      for (uint256 i = 0; i < tokens.length; i++) {
        address token = tokens[i];
        bool fromSelf = from == address(0) || token.isNative();
        uint256 amount = fromSelf ? token.selfBalance() : token.balanceOf(from);
        // The source keeps 1 wei of a non-zero balance
        if (amount > 0) {
          unchecked {
            --amount;
          }
        }
        if (!fromSelf) {
          // forge-lint: disable-next-line(calls-loop)
          uint256 allowance = IERC20(token).allowance(from, address(this));
          if (allowance < amount) {
            amount = allowance;
          }
        }

        if (amount < minAmounts[i]) {
          // forge-lint: disable-next-line(require-revert-in-loop)
          revert InsufficientReceivedAmount(token, amount, minAmounts[i]);
        }

        if (fromSelf) {
          token.safeTransfer(to, amount);
        } else {
          // forge-lint: disable-next-line(arbitrary-send-erc20)
          token.safeTransferFrom(from, to, amount);
        }
      }
    }

    for (uint256 i = 0; i < tokens.length; i++) {
      uint256 receivedAmount = tokens[i].balanceOf(to) - amounts[i];
      if (receivedAmount < minAmounts[i]) {
        // forge-lint: disable-next-line(require-revert-in-loop)
        revert InsufficientReceivedAmount(tokens[i], receivedAmount, minAmounts[i]);
      }
      amounts[i] = receivedAmount;
    }

    return abi.encode(amounts);
  }
}
