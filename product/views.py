from django.shortcuts import get_object_or_404
from rest_framework.viewsets import ModelViewSet
from rest_framework.permissions import IsAuthenticated
from product.models import Product
from product.serializers import ProductSerializer
from supplier.models import Supplier
from category.models import Category
from product.permissions import ProductPermissions


# Create your views here.
class ProductViewSets(ModelViewSet):
    queryset = Product.objects.select_related('category').select_related('supplier').all()
    serializer_class = ProductSerializer
    permission_classes = [IsAuthenticated, ProductPermissions]

    def create(self, request, *args, **kwargs):
        # validate these fields or you will get 500 when facing invalid data
        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        supplier_id = serializer.validated_data['supplier_id']
        category_id = serializer.validated_data['category_id']

        get_object_or_404(Supplier, id=supplier_id)
        get_object_or_404(Category, id=category_id)
        return super().create(request, *args, **kwargs)

    def update(self, request, *args, **kwargs):
        # validate these fields or you will get 500 when facing invalid data

        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        supplier_id = serializer.validated_data['supplier_id']
        category_id = serializer.validated_data['category_id']

        get_object_or_404(Supplier, id=supplier_id)
        get_object_or_404(Category, id=category_id)
        return super().update(request, *args, **kwargs)
