
class BaseRegressor:
    def __init__(self, alias):
        self.alias = alias
    def regression(self, data, country):
        raise NotImplementedError()