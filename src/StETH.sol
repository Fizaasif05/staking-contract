// SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

// ═══════════════════════════════════════════════════════
// StETH — Rebasing ERC20 Token
// Lido ka stETH jaisa — balance automatically badhta hai
// Shares track hoti hain andar se, ETH value bahar dikhti hai
// ═══════════════════════════════════════════════════════

contract StETH {

    // ─────────────────────────────────────────
    // STORAGE
    // ─────────────────────────────────────────

    // andar shares hain — ETH nahi
    mapping(address => uint256) internal _shares;
    mapping(address => mapping(address => uint256)) private _allowances;

    uint256 public totalShares;
    uint256 public totalPooledETH;

    // only LidoStaking contract yeh call kar sakta hai
    address public lidoStaking;

    string public constant name     = "Liquid Staked Ether 2.0";
    string public constant symbol   = "stETH";
    uint8  public constant decimals = 18;

    // ─────────────────────────────────────────
    // EVENTS (ERC20 standard)
    // ─────────────────────────────────────────

    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);
    event SharesMinted(address indexed user, uint256 shares, uint256 ethAmount);
    event SharesBurned(address indexed user, uint256 shares, uint256 ethAmount);
    event TotalPooledETHUpdated(uint256 newTotal);

    // ─────────────────────────────────────────
    // MODIFIERS
    // ─────────────────────────────────────────

    modifier onlyLido() {
        require(msg.sender == lidoStaking, "Sirf LidoStaking call kar sakta hai");
        _;
    }

    // ─────────────────────────────────────────
    // CONSTRUCTOR
    // ─────────────────────────────────────────

    constructor(address _lidoStaking) {
        lidoStaking = _lidoStaking;
    }

    // ─────────────────────────────────────────
    // REBASING MAGIC — balanceOf
    // shares same rehti hain, ETH value badhti hai
    // ─────────────────────────────────────────

    function balanceOf(address account) public view returns (uint256) {
        return getETHByShares(_shares[account]);
    }

    function totalSupply() public view returns (uint256) {
        return totalPooledETH;
    }

    function sharesOf(address account) public view returns (uint256) {
        return _shares[account];
    }

    // ─────────────────────────────────────────
    // CONVERSION
    // ─────────────────────────────────────────

    function getSharesByETH(uint256 ethAmount) public view returns (uint256) {
        if (totalPooledETH == 0 || totalShares == 0) return ethAmount;
        return (ethAmount * totalShares) / totalPooledETH;
    }

    function getETHByShares(uint256 sharesAmount) public view returns (uint256) {
        if (totalShares == 0) return 0;
        return (sharesAmount * totalPooledETH) / totalShares;
    }

    // ─────────────────────────────────────────
    // MINT / BURN — sirf LidoStaking
    // ─────────────────────────────────────────

    function mint(address user, uint256 ethAmount) external onlyLido returns (uint256 sharesIssued) {
        sharesIssued = getSharesByETH(ethAmount);
        if (totalShares == 0) sharesIssued = ethAmount; // pehli baar 1:1

        _shares[user]  += sharesIssued;
        totalShares    += sharesIssued;
        totalPooledETH += ethAmount;

        emit SharesMinted(user, sharesIssued, ethAmount);
        emit Transfer(address(0), user, ethAmount);
    }

    function burn(address user, uint256 ethAmount) external onlyLido returns (uint256 sharesBurned) {
        sharesBurned = getSharesByETH(ethAmount);
        require(_shares[user] >= sharesBurned, "Shares kam hain");

        _shares[user]  -= sharesBurned;
        totalShares    -= sharesBurned;
        totalPooledETH -= ethAmount;

        emit SharesBurned(user, sharesBurned, ethAmount);
        emit Transfer(user, address(0), ethAmount);
    }

    // rewards add hone pe sirf totalPooledETH badhao
    // shares same rehti hain → balanceOf automatically badhta hai
    function addRewards(uint256 rewardAmount) external onlyLido {
        totalPooledETH += rewardAmount;
        emit TotalPooledETHUpdated(totalPooledETH);
    }

    // ─────────────────────────────────────────
    // ERC20: transfer / approve
    // ─────────────────────────────────────────

    function transfer(address to, uint256 ethAmount) external returns (bool) {
        _transferShares(msg.sender, to, ethAmount);
        return true;
    }

    function approve(address spender, uint256 amount) external returns (bool) {
        _allowances[msg.sender][spender] = amount;
        emit Approval(msg.sender, spender, amount);
        return true;
    }

    function transferFrom(address from, address to, uint256 amount) external returns (bool) {
        require(_allowances[from][msg.sender] >= amount, "Allowance kam hai");
        _allowances[from][msg.sender] -= amount;
        _transferShares(from, to, amount);
        return true;
    }

    function allowance(address owner, address spender) external view returns (uint256) {
        return _allowances[owner][spender];
    }

    function _transferShares(address from, address to, uint256 ethAmount) internal {
        uint256 sharesToMove = getSharesByETH(ethAmount);
        require(_shares[from] >= sharesToMove, "Balance kam hai");
        _shares[from] -= sharesToMove;
        _shares[to]   += sharesToMove;
        emit Transfer(from, to, ethAmount);
    }
}
