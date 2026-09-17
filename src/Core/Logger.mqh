#ifndef GOLDGUARD_LOGGER_MQH
#define GOLDGUARD_LOGGER_MQH

class GoldGuardLogger
  {
private:
   bool m_debug_enabled;

   void Write(const ENUM_GOLDGUARD_LOG_LEVEL level, const string message)
     {
      if(level == GOLDGUARD_LOG_DEBUG && !m_debug_enabled)
         return;

      string label = "INFO";
      if(level == GOLDGUARD_LOG_DEBUG)
         label = "DEBUG";
      else if(level == GOLDGUARD_LOG_WARNING)
         label = "WARNING";
      else if(level == GOLDGUARD_LOG_ERROR)
         label = "ERROR";

      Print(GOLDGUARD_LOG_PREFIX + "[" + label + "] " + message);
     }

public:
   GoldGuardLogger() : m_debug_enabled(false) {}

   void Initialize(const bool enable_debug)
     {
      m_debug_enabled = enable_debug;
     }

   void Debug(const string message)   { Write(GOLDGUARD_LOG_DEBUG, message); }
   void Info(const string message)    { Write(GOLDGUARD_LOG_INFO, message); }
   void Warning(const string message) { Write(GOLDGUARD_LOG_WARNING, message); }
   void Error(const string message)   { Write(GOLDGUARD_LOG_ERROR, message); }
  };

#endif
