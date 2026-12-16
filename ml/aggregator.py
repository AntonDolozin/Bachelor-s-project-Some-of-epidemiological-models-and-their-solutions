
class Aggregator:
    def __init__(self):
        self.regressors= []
        self._pos = 0

    def __next__(self):
        if self._pos < len(self.regressors):
            result = self.regressors[self._pos]
            self._pos += 1
            return result
        else:
            raise StopIteration

    def __iter__(self):
        return self

    def register(self, regressor):
        for item in self.regressors:
            if item.alias == regressor.alias:
                raise ValueError(f'Regressor with alias "{regressor.alias}" already registered')
        self.regressors.append(regressor)



    def get(self, alias):
        for item in self.regressors:
                if alias == item.alias:
                    return item


        return None