from abc import ABC, abstractmethod
class PlotMixin(ABC):
    @abstractmethod
    def plot_real_data(self, country):
        raise NotImplementedError()