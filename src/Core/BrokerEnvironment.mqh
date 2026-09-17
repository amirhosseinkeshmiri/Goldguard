#ifndef GOLDGUARD_BROKER_ENVIRONMENT_MQH
#define GOLDGUARD_BROKER_ENVIRONMENT_MQH

string GGAccountModeText(const ENUM_ACCOUNT_TRADE_MODE mode)
  {
   if(mode == ACCOUNT_TRADE_MODE_DEMO) return "DEMO";
   if(mode == ACCOUNT_TRADE_MODE_CONTEST) return "CONTEST";
   if(mode == ACCOUNT_TRADE_MODE_REAL) return "REAL";
   return "UNKNOWN";
  }

bool GGReadSymbolDouble(const string symbol, const ENUM_SYMBOL_INFO_DOUBLE property,
                        const string label, double &value, GoldGuardLogger &logger)
  {
   value = 0.0;
   ResetLastError();
   if(!SymbolInfoDouble(symbol, property, value))
     {
      logger.Error(label + " unavailable; error " + IntegerToString(GetLastError()));
      return false;
     }
   logger.Info(label + ": " + (string)value);
   return true;
  }

bool GGReadSymbolInteger(const string symbol, const ENUM_SYMBOL_INFO_INTEGER property,
                         const string label, long &value, GoldGuardLogger &logger)
  {
   value = 0;
   ResetLastError();
   if(!SymbolInfoInteger(symbol, property, value))
     {
      logger.Error(label + " unavailable; error " + IntegerToString(GetLastError()));
      return false;
     }
   logger.Info(label + ": " + (string)value);
   return true;
  }

bool GGReadAccountDouble(const ENUM_ACCOUNT_INFO_DOUBLE property, const string label,
                         double &value, GoldGuardLogger &logger)
  {
   value = 0.0;
   ResetLastError();
   value = AccountInfoDouble(property);
   const int error = GetLastError();
   if(error != 0)
     {
      logger.Error(label + " unavailable; error " + IntegerToString(error));
      return false;
     }
   logger.Info(label + ": " + (string)value);
   return true;
  }

bool GGReadAccountInteger(const ENUM_ACCOUNT_INFO_INTEGER property, const string label,
                          long &value, GoldGuardLogger &logger)
  {
   value = 0;
   ResetLastError();
   value = AccountInfoInteger(property);
   const int error = GetLastError();
   if(error != 0)
     {
      logger.Error(label + " unavailable; error " + IntegerToString(error));
      return false;
     }
   logger.Info(label + ": " + (string)value);
   return true;
  }

bool GGReadSymbolSnapshot(const string symbol, GGSymbolSnapshot &snapshot,
                          GoldGuardLogger &logger)
  {
   ZeroMemory(snapshot);
   snapshot.symbol = symbol;
   bool ok = true;
   long raw = 0;
   logger.Info("----- Symbol -----");

   if(!GGReadSymbolInteger(symbol, SYMBOL_DIGITS, "Digits", raw, logger)) ok = false;
   snapshot.digits = (int)raw;
   if(!GGReadSymbolDouble(symbol, SYMBOL_POINT, "Point", snapshot.point, logger)) ok = false;
   if(!GGReadSymbolDouble(symbol, SYMBOL_VOLUME_MIN, "Volume min", snapshot.volumeMin, logger)) ok = false;
   if(!GGReadSymbolDouble(symbol, SYMBOL_VOLUME_MAX, "Volume max", snapshot.volumeMax, logger)) ok = false;
   if(!GGReadSymbolDouble(symbol, SYMBOL_VOLUME_STEP, "Volume step", snapshot.volumeStep, logger)) ok = false;
   if(!GGReadSymbolDouble(symbol, SYMBOL_VOLUME_LIMIT, "Volume limit", snapshot.volumeLimit, logger)) ok = false;
   if(!GGReadSymbolDouble(symbol, SYMBOL_TRADE_TICK_SIZE, "Tick size", snapshot.tickSize, logger)) ok = false;
   if(!GGReadSymbolDouble(symbol, SYMBOL_TRADE_TICK_VALUE, "Tick value", snapshot.tickValue, logger)) ok = false;
   if(!GGReadSymbolDouble(symbol, SYMBOL_TRADE_TICK_VALUE_PROFIT, "Tick value profit", snapshot.tickValueProfit, logger)) ok = false;
   if(!GGReadSymbolDouble(symbol, SYMBOL_TRADE_TICK_VALUE_LOSS, "Tick value loss", snapshot.tickValueLoss, logger)) ok = false;
   if(!GGReadSymbolDouble(symbol, SYMBOL_TRADE_CONTRACT_SIZE, "Contract size", snapshot.contractSize, logger)) ok = false;
   if(!GGReadSymbolInteger(symbol, SYMBOL_TRADE_STOPS_LEVEL, "Stops level (points)", raw, logger)) ok = false;
   snapshot.stopsLevelPoints = (int)raw;
   if(!GGReadSymbolInteger(symbol, SYMBOL_TRADE_FREEZE_LEVEL, "Freeze level (points)", raw, logger)) ok = false;
   snapshot.freezeLevelPoints = (int)raw;
   if(!GGReadSymbolInteger(symbol, SYMBOL_TRADE_MODE, "Trade mode code", raw, logger)) ok = false;
   snapshot.tradeMode = (ENUM_SYMBOL_TRADE_MODE)raw;
   logger.Info("Symbol Trade Mode: " + EnumToString(snapshot.tradeMode));
   if(!GGReadSymbolInteger(symbol, SYMBOL_TRADE_EXEMODE, "Execution mode code", raw, logger)) ok = false;
   snapshot.executionMode = (ENUM_SYMBOL_TRADE_EXECUTION)raw;
   logger.Info("Execution Mode: " + EnumToString(snapshot.executionMode));
   if(!GGReadSymbolInteger(symbol, SYMBOL_TRADE_CALC_MODE, "Calculation mode code", raw, logger)) ok = false;
   snapshot.calculationMode = (ENUM_SYMBOL_CALC_MODE)raw;
   logger.Info("Calculation Mode: " + EnumToString(snapshot.calculationMode));
   if(!GGReadSymbolInteger(symbol, SYMBOL_FILLING_MODE, "Filling mode flags", snapshot.fillingMode, logger)) ok = false;
   if(!GGReadSymbolInteger(symbol, SYMBOL_ORDER_MODE, "Order mode flags", snapshot.orderMode, logger)) ok = false;
   return ok;
  }

bool GGReadAccountSnapshot(GGAccountSnapshot &snapshot, GoldGuardLogger &logger)
  {
   ZeroMemory(snapshot);
   bool ok = true;
   long raw = 0;
   logger.Info("----- Account -----");
   if(!GGReadAccountDouble(ACCOUNT_BALANCE, "Balance", snapshot.balance, logger)) ok = false;
   if(!GGReadAccountDouble(ACCOUNT_EQUITY, "Equity", snapshot.equity, logger)) ok = false;
   if(!GGReadAccountDouble(ACCOUNT_MARGIN, "Margin", snapshot.margin, logger)) ok = false;
   if(!GGReadAccountDouble(ACCOUNT_MARGIN_FREE, "Free margin", snapshot.freeMargin, logger)) ok = false;

   ResetLastError();
   snapshot.currency = AccountInfoString(ACCOUNT_CURRENCY);
   if(GetLastError() != 0 || snapshot.currency == "")
     {
      logger.Error("Account currency unavailable");
      ok = false;
     }
   else
      logger.Info("Currency: " + snapshot.currency);

   if(!GGReadAccountInteger(ACCOUNT_LEVERAGE, "Leverage", snapshot.leverage, logger)) ok = false;
   if(GGReadAccountInteger(ACCOUNT_TRADE_MODE, "Account trade mode code", raw, logger))
     {
      snapshot.tradeMode = (ENUM_ACCOUNT_TRADE_MODE)raw;
      logger.Info("Account Type: " + GGAccountModeText(snapshot.tradeMode));
     }
   else
     {
      snapshot.tradeMode = (ENUM_ACCOUNT_TRADE_MODE)-1;
      logger.Info("Account Type: UNKNOWN");
      ok = false;
     }
   if(GGReadAccountInteger(ACCOUNT_MARGIN_MODE, "Margin mode code", raw, logger))
     {
      snapshot.marginMode = (ENUM_ACCOUNT_MARGIN_MODE)raw;
      logger.Info("Account Margin Mode: " + EnumToString(snapshot.marginMode));
     }
   else
     {
      snapshot.marginMode = (ENUM_ACCOUNT_MARGIN_MODE)-1;
      logger.Info("Account Margin Mode: UNKNOWN");
      ok = false;
     }
   if(!GGReadAccountInteger(ACCOUNT_TRADE_ALLOWED, "Account trading allowed", raw, logger)) ok = false;
   snapshot.tradeAllowed = (raw != 0);
   if(!GGReadAccountInteger(ACCOUNT_TRADE_EXPERT, "Expert trading allowed", raw, logger)) ok = false;
   snapshot.expertTradingAllowed = (raw != 0);
   if(!GGReadAccountInteger(ACCOUNT_FIFO_CLOSE, "FIFO close required", raw, logger)) ok = false;
   snapshot.fifoClose = (raw != 0);
   logger.Info("FIFO Close: " + (snapshot.fifoClose ? "YES" : "NO"));
   if(!GGReadAccountInteger(ACCOUNT_HEDGE_ALLOWED, "Hedging allowed", raw, logger)) ok = false;
   snapshot.hedgeAllowed = (raw != 0);
   logger.Info("Hedge Allowed: " + (snapshot.hedgeAllowed ? "YES" : "NO"));
   return ok;
  }

void GGReadPermissionSnapshot(GGPermissionSnapshot &snapshot, GoldGuardLogger &logger)
  {
   snapshot.terminalConnected = (TerminalInfoInteger(TERMINAL_CONNECTED) != 0);
   snapshot.terminalTradingAllowed = (TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) != 0);
   snapshot.programTradingAllowed = (MQLInfoInteger(MQL_TRADE_ALLOWED) != 0);
   logger.Info("Terminal Connected: " + (snapshot.terminalConnected ? "YES" : "NO"));
   logger.Info("Terminal Algo Trading Allowed: " + (snapshot.terminalTradingAllowed ? "YES" : "NO"));
   logger.Info("Program Trading Allowed: " + (snapshot.programTradingAllowed ? "YES" : "NO"));
  }

bool GGSymbolCapabilitiesValid(const GGSymbolSnapshot &symbol, GoldGuardLogger &logger)
  {
   if(symbol.digits < 0 || !MathIsValidNumber(symbol.point) ||
      !MathIsValidNumber(symbol.tickSize) ||
      !MathIsValidNumber(symbol.volumeMin) ||
      !MathIsValidNumber(symbol.volumeMax) ||
      !MathIsValidNumber(symbol.volumeStep) ||
      !MathIsValidNumber(symbol.volumeLimit) ||
      !MathIsValidNumber(symbol.contractSize) ||
      symbol.point <= 0.0 || symbol.tickSize <= 0.0 ||
      symbol.volumeMin <= 0.0 || symbol.volumeMax < symbol.volumeMin ||
      symbol.volumeStep <= 0.0 || symbol.volumeLimit < 0.0 ||
      symbol.contractSize <= 0.0 || symbol.stopsLevelPoints < 0 ||
      symbol.freezeLevelPoints < 0)
     {
      logger.Warning("Invalid symbol price, volume, contract, or stop metadata");
      return false;
     }
   if(!MathIsValidNumber(symbol.tickValue) ||
      !MathIsValidNumber(symbol.tickValueProfit) ||
      !MathIsValidNumber(symbol.tickValueLoss) ||
      symbol.tickValue < 0.0 || symbol.tickValueProfit < 0.0 ||
      symbol.tickValueLoss < 0.0)
     {
      logger.Warning("Invalid tick monetary values");
      return false;
     }
   if(symbol.tickValue == 0.0 || symbol.tickValueProfit == 0.0 ||
      symbol.tickValueLoss == 0.0)
     {
      logger.Warning("One or more optional tick monetary values are zero; broker value retained and readiness blocked");
      return false;
     }
   if(symbol.tradeMode != SYMBOL_TRADE_MODE_FULL || symbol.orderMode == 0)
     {
      logger.Warning("Symbol does not report full trading capability");
      return false;
     }
   return true;
  }

bool GGAccountEnvironmentValid(const GGAccountSnapshot &account, GoldGuardLogger &logger)
  {
   if(account.currency == "" || account.leverage <= 0 ||
      !MathIsValidNumber(account.balance) ||
      !MathIsValidNumber(account.equity) ||
      !MathIsValidNumber(account.margin) ||
      !MathIsValidNumber(account.freeMargin) ||
      account.equity <= 0.0)
     {
      logger.Warning("Account currency, leverage, or equity is invalid");
      return false;
     }
   if(GGAccountModeText(account.tradeMode) == "UNKNOWN")
     {
      logger.Warning("Account type is unknown");
      return false;
     }
   return true;
  }

bool GGPermissionsValid(const GGAccountSnapshot &account,
                        const GGPermissionSnapshot &permissions,
                        GoldGuardLogger &logger)
  {
   if(!permissions.terminalConnected || !permissions.terminalTradingAllowed ||
      !permissions.programTradingAllowed || !account.tradeAllowed ||
      !account.expertTradingAllowed)
     {
      logger.Warning("One or more trading permissions are unavailable");
      return false;
     }
   return true;
  }

bool GGDemoSafetyValid(const GGAccountSnapshot &account, const bool require_demo,
                       GoldGuardLogger &logger)
  {
   logger.Info("Require Demo Account: " + (require_demo ? "YES" : "NO"));
   if(require_demo && account.tradeMode == ACCOUNT_TRADE_MODE_REAL)
     {
      logger.Warning("DEMO SAFETY: REAL account detected; future trading readiness blocked");
      logger.Info("Demo Safety: BLOCKED");
      return false;
     }
   if(require_demo && account.tradeMode != ACCOUNT_TRADE_MODE_DEMO)
     {
      logger.Warning("Demo account required but account type is not DEMO");
      logger.Info("Demo Safety: BLOCKED");
      return false;
     }
   logger.Info("Demo Safety: PASS");
   return true;
  }

bool GGInspectBrokerEnvironment(const string symbol, const bool require_demo,
                                GGSymbolSnapshot &symbol_snapshot,
                                GGAccountSnapshot &account_snapshot,
                                GGPermissionSnapshot &permission_snapshot,
                                GoldGuardLogger &logger)
  {
   logger.Info("===== GoldGuard Environment =====");
   logger.Info("Version: " + GOLDGUARD_SEMANTIC_VERSION);
   logger.Info("Symbol: " + symbol);
   const bool symbol_ok = GGReadSymbolSnapshot(symbol, symbol_snapshot, logger);
   const bool account_ok = GGReadAccountSnapshot(account_snapshot, logger);
   logger.Info("----- Permissions -----");
   GGReadPermissionSnapshot(permission_snapshot, logger);
   logger.Info("Account Trading Allowed: " + (account_snapshot.tradeAllowed ? "YES" : "NO"));
   logger.Info("Account Expert Trading Allowed: " +
               (account_snapshot.expertTradingAllowed ? "YES" : "NO"));
   logger.Info("----- Safety -----");
   const bool demo_safety_valid = GGDemoSafetyValid(account_snapshot, require_demo, logger);
   logger.Info("----- Readiness -----");
   const bool symbol_capabilities_valid = symbol_ok &&
                                          GGSymbolCapabilitiesValid(symbol_snapshot, logger);
   const bool account_environment_valid = account_ok &&
                                          GGAccountEnvironmentValid(account_snapshot, logger);
   const bool permissions_valid = GGPermissionsValid(account_snapshot, permission_snapshot, logger);
   const bool ready = symbol_capabilities_valid && account_environment_valid &&
                      permissions_valid && demo_safety_valid;
   logger.Info(ready ? "READY FOR FUTURE TRADING" : "NOT READY FOR FUTURE TRADING");
   logger.Info("Phase 1 contains no trade execution capability.");
   return ready;
  }

#endif
